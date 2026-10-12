"""Builds a deck in two steps, with the quiz in between.

Prepare: pick the words and find the expressions, chunk by chunk from where the learner is watching, and
send every card untranslated so the quiz can ask about it. Translate: once the quiz is over, translate only
the cards the learner said they don't know, again starting where they are watching.

Every result is saved as soon as it arrives, so quitting or crashing loses at most the LLM request in
flight, and a later run does only what is still left.
"""

import asyncio
import logging

from sqlalchemy.orm import Session, sessionmaker

from repositories import DeckRepository, SubtitleRepository, WordStatusRepository
from services.learner import Learner
from services.llm import InvalidOutput, LLMClient
from services.vocabulary.card_translator import BATCH_MAX
from services.vocabulary import (
    CardTranslator, ExpressionFinder, WordPicker, card_request, chunk_bounds, keep_real_expressions, with_overlap,
)

FIRST_BATCH = 5  # small, so the feed gets its first cards after one short LLM call

log = logging.getLogger(__name__)


class DeckBuilder:
    def __init__(self, sessions: sessionmaker[Session], deck_id: int, llm: LLMClient, learner: Learner,
                 settings: dict):
        self.sessions = sessions
        self.deck_id = deck_id
        self.learner = learner
        self.lang = learner.target_lang
        self.word_picker = WordPicker(learner.target_lang, settings["zipf_thresholds"], settings["candidate_cap"])
        self.expression_finder = ExpressionFinder(llm, learner)
        self.translator = CardTranslator(llm, learner, settings["context_length"])

    async def prepare(self, publish=lambda event: None):
        """Pick the words and find the expressions; the deck then waits for the quiz. `publish` gets progress
        and new (untranslated) cards; the final status event is BackgroundJob's."""
        self.publish = publish
        with self.sessions.begin() as s:
            deck = DeckRepository(s).get(self.deck_id)
            self.cues = SubtitleRepository(s).cues(deck.source_id)
            words_picked = deck.content_word_count is not None
        if not words_picked:
            self._progress("words", 0)
            await self._pick_words()
        while (chunk := self._next_chunk_without_expressions()) is not None:
            await self._find_expressions(chunk.idx, chunk.first_cue_idx, chunk.end_cue_idx)

        with self.sessions.begin() as s:
            DeckRepository(s).set_status(self.deck_id, "quiz")
        self._progress("expressions", 1)

    async def translate(self, publish=lambda event: None):
        """Translate the cards the learner doesn't know (failed ones get another try). `publish` gets the
        translated cards."""
        with self.sessions.begin() as s:
            repo = DeckRepository(s)
            deck = repo.get(self.deck_id)
            cues = SubtitleRepository(s).cues(deck.source_id)
            repo.retry_failed(self.deck_id)
        text_by_cue = {c["index"]: c["text"] for c in cues}

        size = FIRST_BATCH
        while (chunk_idx := self._next_chunk_to_translate()) is not None:
            with self.sessions.begin() as s:
                repo = DeckRepository(s)
                requests = [card_request(str(c.id), c.term, c.first_cue_idx, text_by_cue)
                            for c in repo.cards_to_translate(repo.get(self.deck_id), self.lang, chunk_idx)]
            for batch in self.translator.batches(requests, first_size=size):
                size = BATCH_MAX
                cards = await self.translator.translate_batch(batch)
                asked = [int(r["id"]) for r in batch]
                with self.sessions.begin() as s:
                    repo = DeckRepository(s)
                    repo.save_translations({int(i): card for i, card in cards.items()}, asked)
                    rows = [c for c in repo.cards(repo.get(self.deck_id), self.lang, asked) if c["translated"]]
                if rows:
                    publish({"type": "cards", "cards": rows})

        with self.sessions.begin() as s:
            DeckRepository(s).set_status(self.deck_id, "done")

    async def _pick_words(self):
        with self.sessions.begin() as s:
            deck = DeckRepository(s).get(self.deck_id)
            known = WordStatusRepository(s).known_lemmas(deck.profile_id, self.lang)
        tokens = await asyncio.to_thread(self.word_picker.tokenize, self.cues)
        words = self.word_picker.pick(tokens, self.learner.level, known)
        content_words, rare_lemmas = self.word_picker.count_content(tokens, self.learner.level)
        with self.sessions.begin() as s:
            repo = DeckRepository(s)
            deck = repo.get(self.deck_id)
            repo.save_picked_words(deck, chunk_bounds(len(self.cues)), words, content_words, rare_lemmas)
            rows = repo.cards(deck, self.lang)
        self.publish({"type": "cards", "cards": rows})

    def _next_chunk_without_expressions(self):
        """Read fresh each time, so a seek moves the work along with the learner."""
        with self.sessions.begin() as s:
            repo = DeckRepository(s)
            chunk = repo.next_chunk_without_expressions(self.deck_id, repo.playhead_cue(repo.get(self.deck_id)))
        if chunk is not None:
            self._progress("expressions")
        return chunk

    def _next_chunk_to_translate(self) -> int | None:
        with self.sessions.begin() as s:
            repo = DeckRepository(s)
            deck = repo.get(self.deck_id)
            chunk = repo.next_chunk_to_translate(deck, self.lang, repo.playhead_cue(deck))
            return chunk.idx if chunk else None

    async def _find_expressions(self, chunk_idx: int, first_cue: int, end_cue: int):
        seen = with_overlap(first_cue, end_cue)
        try:
            items = await self.expression_finder.ask_model(self.cues[seen.start:seen.stop])
        except InvalidOutput as e:
            log.error("expressions in chunk %d skipped: %s", chunk_idx, e)
            items = []
        with self.sessions.begin() as s:
            repo = DeckRepository(s)
            deck = repo.get(self.deck_id)
            known = WordStatusRepository(s).known_lemmas(deck.profile_id, self.lang)  # quiz answers so far
            found = keep_real_expressions(items, self.cues, skip=known | repo.lemmas(self.deck_id))
            added = repo.add_cards(self.deck_id, chunk_idx, found)
            repo.mark_expressions_found(self.deck_id, chunk_idx)
            rows = repo.cards(deck, self.lang, [c.id for c in added]) if added else []
        if rows:
            self.publish({"type": "cards", "cards": rows})

    def _progress(self, step: str, fraction: float | None = None):
        if fraction is None:
            with self.sessions.begin() as s:
                fraction = deck_progress(DeckRepository(s), self.deck_id)
        self.publish({"type": "progress", "step": step, "progress": fraction})


def deck_progress(repo: DeckRepository, deck_id: int) -> float:
    """Share of the preparing done: chunks with their expressions found, 0 before the words are picked."""
    total = repo.chunk_count(deck_id)
    return 1 - repo.chunks_without_expressions(deck_id) / total if total else 0
