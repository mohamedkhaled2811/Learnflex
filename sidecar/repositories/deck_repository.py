import time

from sqlalchemy import and_, delete, exists, func, not_, or_, select, update
from sqlalchemy.orm import Session

from database.tables import (
    Card, CardOccurrence, Cue, Deck, DeckChunk, DeckRareLemma, DeckWorker, Media, SubtitleSource, WordStatus,
)
from services.vocabulary import CARD_FIELDS

# A builder heartbeats on every chunk; a claim older than this belonged to a process that died.
CLAIM_TTL_MS = 10 * 60 * 1000


def _now_ms() -> int:
    return int(time.time() * 1000)


def _has_pending_cards():
    return exists().where(Card.deck_id == DeckChunk.deck_id, Card.chunk_idx == DeckChunk.idx,
                          Card.translation_status == "pending")


# A chunk is finished once its expressions are found and none of its cards wait for translation.
_UNFINISHED = or_(not_(DeckChunk.expressions_found), _has_pending_cards())


class DeckRepository:
    def __init__(self, session: Session):
        self.session = session

    # --- decks

    def get(self, deck_id: int) -> Deck | None:
        return self.session.get(Deck, deck_id)

    def find(self, cache_key: str) -> Deck | None:
        return self.session.scalar(select(Deck).filter_by(cache_key=cache_key))

    def create(self, profile_id: int, source_id: int, cache_key: str, model: str, prompt_version: int) -> Deck:
        deck = Deck(profile_id=profile_id, source_id=source_id, cache_key=cache_key, model=model,
                    prompt_version=prompt_version, status="running", created_at=int(time.time()))
        self.session.add(deck)
        self.session.flush()
        return deck

    def set_status(self, deck_id: int, status: str):
        self.session.get(Deck, deck_id).status = status

    # --- who is building it (the claim that keeps two sidecar processes apart)

    def claim_deck(self, deck_id: int, instance_id: str, pid: int, now_ms: int | None = None) -> bool:
        """Ownership of `deck_id` for this process. False: another live process is building it.

        A claim whose heartbeat is older than CLAIM_TTL_MS is dropped first, so a process that crashed
        mid-build doesn't lock the deck forever. Claiming a deck this instance already holds is a no-op.
        """
        now = _now_ms() if now_ms is None else now_ms
        self.session.execute(delete(DeckWorker).where(DeckWorker.heartbeat_ms < now - CLAIM_TTL_MS))
        holder = self.session.get(DeckWorker, deck_id)
        if holder is not None:
            return holder.instance_id == instance_id
        self.session.add(DeckWorker(deck_id=deck_id, instance_id=instance_id, pid=pid, heartbeat_ms=now))
        return True

    def heartbeat_deck(self, deck_id: int, instance_id: str, now_ms: int | None = None) -> bool:
        """Keeps this instance's claim alive while it works. False: it lost the claim."""
        holder = self.session.get(DeckWorker, deck_id)
        if holder is None or holder.instance_id != instance_id:
            return False
        holder.heartbeat_ms = _now_ms() if now_ms is None else now_ms
        return True

    def release_deck(self, deck_id: int, instance_id: str):
        """Give the claim back; only this instance's own claim is removed."""
        self.session.execute(delete(DeckWorker).where(DeckWorker.deck_id == deck_id,
                                                      DeckWorker.instance_id == instance_id))

    def deck_owner(self, deck_id: int) -> str | None:
        holder = self.session.get(DeckWorker, deck_id)
        return holder.instance_id if holder else None

    def playhead_cue(self, deck: Deck) -> int:
        """The cue the learner is at: the last one started by the saved playback position, or 0."""
        media = self.session.scalar(select(Media).join(SubtitleSource).where(SubtitleSource.id == deck.source_id))
        position = media.last_position_ms - media.subtitle_offset_ms
        index = self.session.scalar(select(func.max(Cue.idx)).where(Cue.source_id == deck.source_id,
                                                                    Cue.start_ms <= position))
        return index or 0

    # --- picked words: saved once, when the deck is new

    def save_picked_words(self, deck: Deck, chunks: list[tuple[int, int]], words: list[dict],
                          content_word_count: int, rare_lemmas: dict[str, int]):
        """Chunks, a pending card per word, and the counts for the comprehension estimate."""
        self.session.add_all(DeckChunk(deck_id=deck.id, idx=i, first_cue_idx=first, end_cue_idx=end,
                                       expressions_found=False) for i, (first, end) in enumerate(chunks))
        self.session.add_all(DeckRareLemma(deck_id=deck.id, lemma=lemma, occurrence_count=n)
                             for lemma, n in rare_lemmas.items())
        deck.content_word_count = content_word_count
        for chunk_idx, (first, end) in enumerate(chunks):
            self.add_cards(deck.id, chunk_idx, [w for w in words if first <= w["cue"] < end])

    def add_cards(self, deck_id: int, chunk_idx: int, picked: list[dict]) -> list[Card]:
        """Pending cards for picked words or found expressions ({lemma, term, cue, occurrences, type?})."""
        cards = []
        for p in picked:
            card = Card(deck_id=deck_id, chunk_idx=chunk_idx, term=p["term"], lemma=p["lemma"],
                        type=p.get("type", "word"), first_cue_idx=p["cue"], translation_status="pending")
            self.session.add(card)
            self.session.flush()
            self.session.add_all(CardOccurrence(card_id=card.id, cue_idx=cue)
                                 for cue in sorted({o["cue"] for o in p["occurrences"]}))
            cards.append(card)
        return cards

    def lemmas(self, deck_id: int) -> set[str]:
        return set(self.session.scalars(select(Card.lemma).filter_by(deck_id=deck_id)))

    # --- translation work

    def chunk_count(self, deck_id: int) -> int:
        return self.session.scalar(select(func.count()).select_from(DeckChunk).filter_by(deck_id=deck_id))

    def next_chunk(self, deck_id: int, playhead_cue: int) -> DeckChunk | None:
        """The first unfinished chunk at or after the playhead; when none is left ahead, the first one before it."""
        unfinished = select(DeckChunk).where(DeckChunk.deck_id == deck_id, _UNFINISHED).order_by(DeckChunk.idx)
        return (self.session.scalar(unfinished.where(DeckChunk.end_cue_idx > playhead_cue).limit(1))
                or self.session.scalar(unfinished.limit(1)))

    def unfinished_chunk_count(self, deck_id: int) -> int:
        return self.session.scalar(select(func.count()).select_from(DeckChunk)
                                   .where(DeckChunk.deck_id == deck_id, _UNFINISHED))

    def mark_expressions_found(self, deck_id: int, chunk_idx: int):
        self.session.get(DeckChunk, (deck_id, chunk_idx)).expressions_found = True

    def pending_cards(self, deck_id: int, chunk_idx: int) -> list[Card]:
        return list(self.session.scalars(select(Card).filter_by(deck_id=deck_id, chunk_idx=chunk_idx,
                                                                translation_status="pending").order_by(Card.id)))

    def save_translations(self, cards: dict[int, dict | None], asked: list[int]):
        """`cards`: card id → the model's card, or None when it's one the learner knows (dropped).
        Ids in `asked` but not in `cards` failed."""
        for card_id in asked:
            row = self.session.get(Card, card_id)
            if card_id not in cards:
                row.translation_status = "failed"
            elif cards[card_id] is None:
                row.translation_status = "dropped"
            else:
                row.translation_status = "translated"
                for field in CARD_FIELDS:
                    setattr(row, field, cards[card_id].get(field))

    def has_failed_cards(self, deck_id: int) -> bool:
        return self.session.scalar(select(Card.id).filter_by(deck_id=deck_id, translation_status="failed")
                                   .limit(1)) is not None

    def retry_failed(self, deck_id: int):
        """Failed cards become pending again, so a new run asks for them once more."""
        self.session.execute(update(Card).filter_by(deck_id=deck_id, translation_status="failed")
                             .values(translation_status="pending"))

    def translated_count(self, deck_id: int) -> int:
        return self.session.scalar(select(func.count()).select_from(Card)
                                   .filter_by(deck_id=deck_id, translation_status="translated"))

    # --- what the app reads

    def translated_cards(self, deck: Deck, lang: str, card_ids: list[int] | None = None) -> list[dict]:
        """Translated cards in time order, with the learner's word status (None if never set) and the lines
        they occur in: {"cue_idx", "start_ms"}."""
        status = (select(WordStatus.status)
                  .where(WordStatus.profile_id == deck.profile_id, WordStatus.lang == lang,
                         WordStatus.lemma == Card.lemma).scalar_subquery())
        query = (select(Card, status).filter_by(deck_id=deck.id, translation_status="translated")
                 .order_by(Card.first_cue_idx, Card.id))
        if card_ids is not None:
            query = query.where(Card.id.in_(card_ids))
        rows = self.session.execute(query).all()

        occurrences: dict[int, list[dict]] = {}
        for card_id, cue_idx, start_ms in self.session.execute(
            select(CardOccurrence.card_id, CardOccurrence.cue_idx, Cue.start_ms)
            .join(Cue, and_(Cue.source_id == deck.source_id, Cue.idx == CardOccurrence.cue_idx))
            .where(CardOccurrence.card_id.in_([card.id for card, _ in rows]))
            .order_by(CardOccurrence.cue_idx)
        ):
            occurrences.setdefault(card_id, []).append({"cue_idx": cue_idx, "start_ms": start_ms})

        return [
            {"id": card.id, "term": card.term, "lemma": card.lemma, "type": card.type,
             "first_cue_idx": card.first_cue_idx, **{f: getattr(card, f) for f in CARD_FIELDS},
             "status": word_status, "occurrences": occurrences.get(card.id, [])}
            for card, word_status in rows
        ]

    def rare_lemma_counts(self, deck_id: int) -> dict[str, int]:
        rows = self.session.execute(select(DeckRareLemma.lemma, DeckRareLemma.occurrence_count)
                                    .filter_by(deck_id=deck_id))
        return {lemma: n for lemma, n in rows}
