"""A card made on demand, when the learner clicks a word."""

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import NotFound
from controllers.profile_controller import ProfileController
from controllers.settings_controller import SettingsController
from repositories import ProfileRepository, SubtitleRepository, VocabularyRepository
from services.vocabulary import CardTranslator, card_request


class CardController:
    def __init__(self, sessions: sessionmaker[Session], settings: SettingsController, profiles: ProfileController):
        self.sessions = sessions
        self.settings = settings
        self.profiles = profiles

    async def card_for(self, source_id: int, cue_index: int, term: str, rejected: str | None = None) -> dict:
        """One card for `term` as used in line `cue_index`, with `saved` if it is in the vocabulary.
        `rejected` is a translation the learner did not understand; the new card is written more clearly.
        LLMError goes to the caller."""
        with self.sessions.begin() as s:
            text_by_cue = {c["index"]: c["text"] for c in SubtitleRepository(s).cues(source_id)
                           if abs(c["index"] - cue_index) <= 1}
        if cue_index not in text_by_cue:
            raise NotFound(f"No line {cue_index} in subtitle source {source_id}")
        llm = self.settings.make_llm("analysis")
        try:
            translator = CardTranslator(llm, self.profiles.active_learner()[1])
            request = card_request(f"c{cue_index}", term, cue_index, text_by_cue)
            if rejected:
                request["rejected"] = rejected
            card = await translator.translate_one(request)
        finally:
            await llm.aclose()
        with self.sessions.begin() as s:
            profile = ProfileRepository(s).active()
            lemma = (card.get("lemma") or card["term"]).lower()  # the same key VocabularyController.save uses
            card["saved"] = VocabularyRepository(s).find(profile.id, profile.target_lang, lemma) is not None
        return card
