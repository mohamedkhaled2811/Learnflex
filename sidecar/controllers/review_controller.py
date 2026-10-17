"""Reviewing saved words with FSRS: what is due, grading, and the interval each grade would give."""

import time

from sqlalchemy.orm import Session, sessionmaker

from controllers.vocabulary_controller import entry_by_id, entry_view, owned_entry
from repositories import ProfileRepository, VocabularyRepository, WordStatusRepository
from services.review import preview, review

KNOWN_AFTER_DAYS = 21  # ponytail: fixed threshold; tune once there are real reviews


class ReviewController:
    def __init__(self, sessions: sessionmaker[Session]):
        self.sessions = sessions

    def due(self, limit: int) -> dict:
        """{due_count, entries}: what is due now, grouped by film in the film's order; the film with the longest
        overdue (or never reviewed) word first."""
        with self.sessions.begin() as s:
            profile_id = ProfileRepository(s).active().id
            total, rows = VocabularyRepository(s).search(profile_id, due_by=int(time.time()), sort="review", limit=limit)
            return {"due_count": total, "entries": [entry_view(*row) for row in rows]}

    def media(self, media_id: str, limit: int) -> dict:
        """{total, entries}: one film's words still being learned, due or not, in the order the film says them."""
        with self.sessions.begin() as s:
            profile_id = ProfileRepository(s).active().id
            total, rows = VocabularyRepository(s).search(profile_id, media_id=media_id, status="learning",
                                                         sort="timeline", limit=limit)
            return {"total": total, "entries": [entry_view(*row) for row in rows]}

    def grade(self, entry_id: int, rating: str) -> dict:
        """Schedules the next review. Again puts the word back to learning; Easy, or a memory FSRS expects to
        last three weeks, makes it known."""
        with self.sessions.begin() as s:
            profile = ProfileRepository(s).active()
            entry = owned_entry(s, profile.id, entry_id)
            entry.fsrs_state, entry.due_at, stability = review(entry.fsrs_state, rating)
            VocabularyRepository(s).log_review(entry.id, rating)
            status = ("learning" if rating == "again" else
                      "known" if rating == "easy" or stability >= KNOWN_AFTER_DAYS else None)
            if status:
                WordStatusRepository(s).save(profile.id, entry.lang, entry.lemma, status)
            return entry_by_id(s, profile.id, entry.id)

    def preview(self, entry_id: int) -> dict:
        """{again, hard, good, easy}: seconds until due for each grade, for the button labels."""
        with self.sessions.begin() as s:
            profile_id = ProfileRepository(s).active().id
            return preview(owned_entry(s, profile_id, entry_id).fsrs_state)
