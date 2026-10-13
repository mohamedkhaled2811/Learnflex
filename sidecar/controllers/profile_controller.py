"""The learners: who is using the app, their languages and level, and which words they know."""

from sqlalchemy.orm import Session, sessionmaker
from wordfreq import top_n_list

from controllers.errors import Invalid, NotFound
from repositories import ProfileRepository, WordStatusRepository
from services.learner import Learner
from services.vocabulary import lemmatize

LEVELS = ("A1", "A2", "B1", "B2", "C1", "C2")
EDITABLE = ("name", "native_lang", "target_lang", "level")


def profile_view(profile) -> dict:
    return {"id": profile.id, **{f: getattr(profile, f) for f in EDITABLE}}


class ProfileController:
    def __init__(self, sessions: sessionmaker[Session]):
        self.sessions = sessions

    def profiles(self) -> dict:
        with self.sessions.begin() as s:
            profiles = ProfileRepository(s)
            return {"profiles": [profile_view(p) for p in profiles.all()], "active_id": profiles.active().id}

    def create(self, fields: dict, known_top_n: int = 0) -> dict:
        """A new profile, which becomes the active one. `known_top_n`: see `add_known_words`."""
        _check_level(fields["level"])
        with self.sessions.begin() as s:
            profiles = ProfileRepository(s)
            profile = profiles.add(**{f: fields[f] for f in EDITABLE})
            profiles.activate(profile.id)
        if known_top_n:
            self.add_known_words(top_n=known_top_n)
        return profile_view(profile)

    def activate(self, profile_id: int) -> dict:
        with self.sessions.begin() as s:
            profiles = ProfileRepository(s)
            profile = profiles.get(profile_id)
            if profile is None:
                raise NotFound(f"No profile {profile_id}")
            profiles.activate(profile_id)
            return profile_view(profile)

    def active(self) -> dict:
        with self.sessions.begin() as s:
            return profile_view(ProfileRepository(s).active())

    def active_learner(self) -> tuple[int, Learner]:
        """(profile id, Learner) of the active profile."""
        with self.sessions.begin() as s:
            p = ProfileRepository(s).active()
            return p.id, Learner(p.native_lang, p.target_lang, p.level)

    def update_active(self, changes: dict) -> dict:
        _check_level(changes.get("level", LEVELS[0]))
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

    def add_known_words(self, top_n: int = 0, words: list[str] = ()) -> dict:
        """Marks the `top_n` most common words of the target language, and/or `words`, as known.
        Words the learner already has a status for keep it: one they are learning stays learning."""
        _, learner = self.active_learner()
        candidates = list(words) + (top_n_list(learner.target_lang, top_n) if top_n else [])
        lemmas = lemmatize(learner.target_lang, candidates)
        with self.sessions.begin() as s:
            profile = ProfileRepository(s).active()
            statuses = WordStatusRepository(s)
            new = lemmas - statuses.lemmas_with_status(profile.id, profile.target_lang)
            for lemma in new:
                statuses.save(profile.id, profile.target_lang, lemma, "known")
        return {"added": len(new)}


def _check_level(level: str):
    if level not in LEVELS:
        raise Invalid(f"level must be one of {', '.join(LEVELS)}")
