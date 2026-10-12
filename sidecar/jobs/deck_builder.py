"""Builds a deck: picks the words, then translates chunk by chunk, starting where the learner is watching.

Every card is saved as soon as it's translated, so quitting or crashing loses at most the LLM request in
flight, and a later run translates only what is still pending.
"""

import asyncio
import logging

from sqlalchemy.orm import Session, sessionmaker

from repositories import DeckRepository, SubtitleRepository, WordStatusRepository
from services.learner import Learner
from services.llm import InvalidOutput, LLMClient, TurnGate
from services.vocabulary.card_translator import BATCH_MAX
from services.vocabulary import (
    CardTranslator, ExpressionFinder, WordPicker, card_request, chunk_bounds, keep_real_expressions, with_overlap,
)

FIRST_BATCH = 5  # small, so the quiz has its first cards after one short LLM call

log = logging.getLogger(__name__)


class DeckBuilder:
    def __init__(self, sessions: sessionmaker[Session], deck_id: int, llm: LLMClient, learner: Learner,
                 settings: dict, instance_id: str = "", turns: TurnGate | None = None):
        self.sessions = sessions
        self.deck_id = deck_id
        self.instance_id = instance_id
        # One per app (server.py passes the shared one): the deck waits for whatever the learner asked for.
        self.turns = turns or TurnGate()
        self.learner = learner
        self.word_picker = WordPicker(learner.target_lang, settings["zipf_thresholds"], settings["candidate_cap"])
        self.expression_finder = ExpressionFinder(llm, learner)
        self.translator = CardTranslator(llm, learner, settings["context_length"])
        self.first_batch = True

    async def run(self, publish=lambda event: None):
        """Build (or finish) the deck. `publish` gets progress, newly translated cards, and nothing else;
        the final status event is BackgroundJob's."""
        self.publish = publish
        with self.sessions.begin() as s:
            deck = DeckRepository(s).get(self.deck_id)
            self.cues = SubtitleRepository(s).cues(deck.source_id)
            self.known = WordStatusRepository(s).known_lemmas(deck.profile_id, self.learner.target_lang)
            words_picked = deck.content_word_count is not None
            DeckRepository(s).retry_failed(self.deck_id)
        self.text_by_cue = {c["index"]: c["text"] for c in self.cues}

        if not words_picked:
            self._progress("words", 0)
            await self._pick_words()
        while (chunk := self._next_chunk()) is not None:
            await self._translate_pending(chunk.idx)
            if not chunk.expressions_found:
                await self._find_expressions(chunk.idx, chunk.first_cue_idx, chunk.end_cue_idx)
                await self._translate_pending(chunk.idx)

        with self.sessions.begin() as s:
            DeckRepository(s).set_status(self.deck_id, "done")
        self._progress("cards", 1)

    async def _pick_words(self):
        tokens = await asyncio.to_thread(self.word_picker.tokenize, self.cues)
        words = self.word_picker.pick(tokens, self.learner.level, self.known)
        content_words, rare_lemmas = self.word_picker.count_content(tokens, self.learner.level)
        with self.sessions.begin() as s:
            repo = DeckRepository(s)
            repo.save_picked_words(repo.get(self.deck_id), chunk_bounds(len(self.cues)), words, content_words,
                                   rare_lemmas)

    def _next_chunk(self):
        """The chunk to work on next, read fresh each time so a seek moves the work along with the learner."""
        with self.sessions.begin() as s:
            repo = DeckRepository(s)
            chunk = repo.next_chunk(self.deck_id, repo.playhead_cue(repo.get(self.deck_id)))
        if chunk is not None:
            self._progress("cards")
        return chunk

    async def _translate_pending(self, chunk_idx: int):
        with self.sessions.begin() as s:
            requests = [card_request(str(c.id), c.term, c.first_cue_idx, self.text_by_cue)
                        for c in DeckRepository(s).pending_cards(self.deck_id, chunk_idx)]
        batches = self.translator.batches(requests, first_size=FIRST_BATCH if self.first_batch else BATCH_MAX)
        for batch in batches:
            self.first_batch = False
            await self.turns.wait_for_quiet()
            cards = await self.translator.translate_batch(batch)
            asked = [int(r["id"]) for r in batch]
            with self.sessions.begin() as s:
                repo = DeckRepository(s)
                repo.save_translations({int(i): card for i, card in cards.items()}, asked)
                rows = repo.translated_cards(repo.get(self.deck_id), self.learner.target_lang, asked)
            if rows:
                self.publish({"type": "cards", "cards": rows})

    async def _find_expressions(self, chunk_idx: int, first_cue: int, end_cue: int):
        seen = with_overlap(first_cue, end_cue)
        await self.turns.wait_for_quiet()
        try:
            items = await self.expression_finder.ask_model(self.cues[seen.start:seen.stop])
        except InvalidOutput as e:
            log.error("expressions in chunk %d skipped: %s", chunk_idx, e)
            items = []
        with self.sessions.begin() as s:
            repo = DeckRepository(s)
            found = keep_real_expressions(items, self.cues, skip=self.known | repo.lemmas(self.deck_id))
            repo.add_cards(self.deck_id, chunk_idx, found)
            repo.mark_expressions_found(self.deck_id, chunk_idx)

    def _progress(self, step: str, fraction: float | None = None):
        with self.sessions.begin() as s:
            repo = DeckRepository(s)
            repo.heartbeat_deck(self.deck_id, self.instance_id)  # keep this process's deck claim alive
            if fraction is None:
                fraction = deck_progress(repo, self.deck_id)
            translated = repo.translated_count(self.deck_id)
        self.publish({"type": "progress", "step": step, "progress": fraction, "cards": translated})


def deck_progress(repo: DeckRepository, deck_id: int) -> float:
    """Share of chunks finished, 0 before the words are picked."""
    total = repo.chunk_count(deck_id)
    return 1 - repo.unfinished_chunk_count(deck_id) / total if total else 0
