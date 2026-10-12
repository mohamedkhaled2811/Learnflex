"""Decks: the cards prepared for a subtitle source. Starting one builds it in the background."""

import hashlib
import json

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import NotFound
from controllers.profile_controller import ProfileController
from controllers.settings_controller import SettingsController
from jobs import BackgroundJob, DeckBuilder, deck_progress, event_stream
from repositories import DeckRepository, SubtitleRepository, WordStatusRepository
from services.learner import Learner
from services.prompts import PROMPT_VERSION


def cache_key(media_id: str, content_hash: str, learner: Learner, profile_id: int, model: str) -> str:
    """A change to any of these means a different deck (SPEC › Caching)."""
    parts = [media_id, content_hash, learner.target_lang, learner.native_lang, learner.level,
             model, PROMPT_VERSION, profile_id]
    return hashlib.sha256(json.dumps(parts).encode()).hexdigest()


class DeckController:
    def __init__(self, sessions: sessionmaker[Session], settings: SettingsController, profiles: ProfileController):
        self.sessions = sessions
        self.settings = settings
        self.profiles = profiles
        self.jobs: dict[int, BackgroundJob] = {}  # by deck id

    async def start(self, source_id: int) -> dict:
        """The deck for this source, learner and model: `done` if finished, otherwise its builder is started
        (or resumed, translating only what is still pending)."""
        profile_id, learner = self.profiles.active_learner()
        llm = self.settings.make_llm("analysis")
        with self.sessions.begin() as s:
            source = SubtitleRepository(s).get_source(source_id)
            if source is None:
                await llm.aclose()
                raise NotFound(f"Unknown subtitle source {source_id}")
            repo = DeckRepository(s)
            key = cache_key(source.media_id, source.content_hash, learner, profile_id, llm.model)
            deck = repo.find(key) or repo.create(profile_id, source_id, key, llm.model, PROMPT_VERSION)
            if deck.id not in self.jobs and (deck.status != "done" or repo.has_failed_cards(deck.id)):
                deck.status = "running"  # unfinished, or finished with cards to ask for again
            deck_id, status = deck.id, deck.status
        if status == "done" or deck_id in self.jobs:
            await llm.aclose()
            return {"deck_id": deck_id, "status": status}

        async def on_end(status: str):
            await llm.aclose()
            if status != "done":  # the builder sets done itself, once everything is saved
                with self.sessions.begin() as s:
                    DeckRepository(s).set_status(deck_id, status)

        builder = DeckBuilder(self.sessions, deck_id, llm, learner, self.settings.load())
        job = self.jobs[deck_id] = BackgroundJob(f"deck {deck_id}")
        job.start(builder.run, on_end).add_done_callback(lambda _: self.jobs.pop(deck_id, None))
        return {"deck_id": deck_id, "status": "running"}

    def cancel(self, deck_id: int):
        """Stops the builder; only the LLM request in flight is lost, and a later start resumes."""
        if deck_id in self.jobs:
            self.jobs[deck_id].task.cancel()

    def cards(self, deck_id: int) -> dict:
        """Status, progress, translated cards so far, and the comprehension counts:
        {"total": content words, "unknown": {rare lemma not known: occurrences}} (None before words are picked).
        The app estimates comprehension as 1 − sum(unknown) ÷ total."""
        lang = self.profiles.active_learner()[1].target_lang
        with self.sessions.begin() as s:
            repo = DeckRepository(s)
            deck = self._get(repo, deck_id)
            comprehension = None
            if deck.content_word_count is not None:
                known = WordStatusRepository(s).known_lemmas(deck.profile_id, lang)
                comprehension = {"total": deck.content_word_count, "unknown": {
                    lemma: n for lemma, n in repo.rare_lemma_counts(deck_id).items() if lemma not in known}}
            return {"status": deck.status, "progress": deck_progress(repo, deck_id),
                    "cards": repo.translated_cards(deck, lang), "comprehension": comprehension}

    def events(self, deck_id: int):
        """SSE: the latest progress at once, then progress, `cards` and a final `status` event."""
        with self.sessions.begin() as s:
            repo = DeckRepository(s)
            deck = self._get(repo, deck_id)
            idle = {"type": "status", "status": deck.status, "progress": deck_progress(repo, deck_id)}
        return event_stream(self.jobs.get(deck_id), idle)

    @staticmethod
    def _get(repo: DeckRepository, deck_id: int):
        deck = repo.get(deck_id)
        if deck is None:
            raise NotFound("Unknown deck")
        return deck
