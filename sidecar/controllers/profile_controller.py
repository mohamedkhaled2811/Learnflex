"""The learner: their languages and level, and which words they know."""

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import Invalid
from repositories import ProfileRepository, WordStatusRepository
from services.learner import Learner

LEVELS = ("A1", "A2", "B1", "B2", "C1", "C2")
EDITABLE = ("name", "native_lang", "target_lang", "level")


def profile_view(profile) -> dict:
    return {"id": profile.id, **{f: getattr(profile, f) for f in EDITABLE}}


class ProfileController:
    def __init__(self, sessions: sessionmaker[Session]):
        self.sessions = sessions

    def active(self) -> dict:
        with self.sessions.begin() as s:
            return profile_view(ProfileRepository(s).active())

    def active_learner(self) -> tuple[int, Learner]:
        """(profile id, Learner) of the active profile."""
        with self.sessions.begin() as s:
            p = ProfileRepository(s).active()
            return p.id, Learner(p.native_lang, p.target_lang, p.level)

    def update_active(self, changes: dict) -> dict:
        if changes.get("level", LEVELS[0]) not in LEVELS:
            raise Invalid(f"level must be one of {', '.join(LEVELS)}")
        with self.sessions.begin() as s:
            profile = ProfileRepository(s).active()
            for field in EDITABLE:
                if changes.get(field) is not None:
                    setattr(profile, field, changes[field])
            return profile_view(profile)

    def set_word_status(self, lemma: str, status: str):
        """Quiz answers, "I know this", Save and review grades, for the active learner's target language."""
        with self.sessions.begin() as s:
            profile = ProfileRepository(s).active()
            WordStatusRepository(s).save(profile.id, profile.target_lang, lemma, status)
