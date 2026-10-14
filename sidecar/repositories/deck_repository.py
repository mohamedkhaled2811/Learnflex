import time

from sqlalchemy import and_, exists, func, select, update
from sqlalchemy.orm import Session

from database.tables import (
    Card, CardOccurrence, Cue, Deck, DeckChunk, DeckRareLemma, Media, SubtitleSource, VocabularyEntry, WordStatus,
)
from services.vocabulary import CARD_FIELDS


def _wanted(deck: Deck, lang: str):
    """Pending cards the learner said they don't know. Only these are translated."""
    return and_(Card.deck_id == deck.id, Card.translation_status == "pending",
                exists().where(WordStatus.profile_id == deck.profile_id, WordStatus.lang == lang,
                               WordStatus.lemma == Card.lemma, WordStatus.status.in_(("unknown", "learning"))))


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
                    prompt_version=prompt_version, status="preparing", created_at=int(time.time()))
        self.session.add(deck)
        self.session.flush()
        return deck

    def latest_for_media(self, profile_id: int, media_id: str) -> Deck | None:
        """The learner's newest deck of any of the video's sources whose words are picked."""
        return self.session.scalar(
            select(Deck).join(SubtitleSource, SubtitleSource.id == Deck.source_id)
            .where(Deck.profile_id == profile_id, SubtitleSource.media_id == media_id,
                   Deck.content_word_count.is_not(None))
            .order_by(Deck.created_at.desc(), Deck.id.desc()).limit(1))

    def set_status(self, deck_id: int, status: str):
        self.session.get(Deck, deck_id).status = status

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

    # --- expressions, before the quiz

    def chunk_count(self, deck_id: int) -> int:
        return self.session.scalar(select(func.count()).select_from(DeckChunk).filter_by(deck_id=deck_id))

    def chunks_without_expressions(self, deck_id: int) -> int:
        return self.session.scalar(select(func.count()).select_from(DeckChunk)
                                   .filter_by(deck_id=deck_id, expressions_found=False))

    def is_prepared(self, deck: Deck) -> bool:
        """Words picked and expressions found everywhere: the quiz has every card."""
        return deck.content_word_count is not None and self.chunks_without_expressions(deck.id) == 0

    def next_chunk_without_expressions(self, deck_id: int, playhead_cue: int) -> DeckChunk | None:
        return self._next_chunk(select(DeckChunk).filter_by(deck_id=deck_id, expressions_found=False),
                                playhead_cue)

    def mark_expressions_found(self, deck_id: int, chunk_idx: int):
        self.session.get(DeckChunk, (deck_id, chunk_idx)).expressions_found = True

    # --- translation, after the quiz

    def next_chunk_to_translate(self, deck: Deck, lang: str, playhead_cue: int) -> DeckChunk | None:
        wanted = exists().where(_wanted(deck, lang), Card.chunk_idx == DeckChunk.idx)
        return self._next_chunk(select(DeckChunk).where(DeckChunk.deck_id == deck.id, wanted), playhead_cue)

    def _next_chunk(self, chunks, playhead_cue: int) -> DeckChunk | None:
        """The first of `chunks` at or after the playhead; when none is left ahead, the first one before it."""
        chunks = chunks.order_by(DeckChunk.idx)
        return (self.session.scalar(chunks.where(DeckChunk.end_cue_idx > playhead_cue).limit(1))
                or self.session.scalar(chunks.limit(1)))

    def cards_to_translate(self, deck: Deck, lang: str, chunk_idx: int) -> list[Card]:
        return list(self.session.scalars(select(Card).where(_wanted(deck, lang), Card.chunk_idx == chunk_idx)
                                         .order_by(Card.id)))

    def save_translations(self, cards: dict[int, dict], asked: list[int]):
        """`cards`: card id → the model's card. Ids in `asked` but not in `cards` failed."""
        for card_id in asked:
            row = self.session.get(Card, card_id)
            if card_id not in cards:
                row.translation_status = "failed"
            else:
                row.translation_status = "translated"
                for field in CARD_FIELDS:
                    setattr(row, field, cards[card_id].get(field))

    def retry_failed(self, deck_id: int):
        """Failed cards become pending again, so a new run asks for them once more."""
        self.session.execute(update(Card).filter_by(deck_id=deck_id, translation_status="failed")
                             .values(translation_status="pending"))

    # --- what the app reads

    def cards(self, deck: Deck, lang: str, card_ids: list[int] | None = None) -> list[dict]:
        """Cards in time order, translated or not (`translated`; the card fields are None until then), with
        the learner's word status (None if never set), whether it is in their vocabulary (`saved`), and the
        lines they occur in: {"cue_idx", "start_ms"}."""
        status = (select(WordStatus.status)
                  .where(WordStatus.profile_id == deck.profile_id, WordStatus.lang == lang,
                         WordStatus.lemma == Card.lemma).scalar_subquery())
        saved = exists().where(VocabularyEntry.profile_id == deck.profile_id, VocabularyEntry.lang == lang,
                               VocabularyEntry.lemma == Card.lemma)
        query = (select(Card, status, saved).filter_by(deck_id=deck.id)
                 .order_by(Card.first_cue_idx, Card.id))
        if card_ids is not None:
            query = query.where(Card.id.in_(card_ids))
        rows = self.session.execute(query).all()

        occurrences: dict[int, list[dict]] = {}
        for card_id, cue_idx, start_ms in self.session.execute(
            select(CardOccurrence.card_id, CardOccurrence.cue_idx, Cue.start_ms)
            .join(Cue, and_(Cue.source_id == deck.source_id, Cue.idx == CardOccurrence.cue_idx))
            .where(CardOccurrence.card_id.in_([card.id for card, _, _ in rows]))
            .order_by(CardOccurrence.cue_idx)
        ):
            occurrences.setdefault(card_id, []).append({"cue_idx": cue_idx, "start_ms": start_ms})

        return [
            {"id": card.id, "term": card.term, "lemma": card.lemma, "type": card.type,
             "first_cue_idx": card.first_cue_idx, "translated": card.translation_status == "translated",
             **{f: getattr(card, f) for f in CARD_FIELDS},
             "status": word_status, "saved": in_vocabulary, "occurrences": occurrences.get(card.id, [])}
            for card, word_status, in_vocabulary in rows
        ]

    def rare_lemma_counts(self, deck_id: int) -> dict[str, int]:
        rows = self.session.execute(select(DeckRareLemma.lemma, DeckRareLemma.occurrence_count)
                                    .filter_by(deck_id=deck_id))
        return {lemma: n for lemma, n in rows}
