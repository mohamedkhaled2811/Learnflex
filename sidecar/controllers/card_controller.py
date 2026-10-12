"""A card made on demand, when the learner clicks a word."""

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import NotFound
from controllers.profile_controller import ProfileController
from controllers.settings_controller import SettingsController
from repositories import SubtitleRepository
from services.llm import TurnGate
from services.vocabulary import CardTranslator, card_request


class CardController:
    def __init__(self, sessions: sessionmaker[Session], settings: SettingsController,
                 profiles: ProfileController, turns: TurnGate | None = None):
        self.sessions = sessions
        self.settings = settings
        self.profiles = profiles
        self.turns = turns or TurnGate()

    async def card_for(self, source_id: int, cue_index: int, term: str) -> dict:
        """One card for `term` as used in line `cue_index`. LLMError goes to the caller."""
        with self.sessions.begin() as s:
            text_by_cue = {c["index"]: c["text"] for c in SubtitleRepository(s).cues(source_id)
                           if abs(c["index"] - cue_index) <= 1}
        if cue_index not in text_by_cue:
            raise NotFound(f"No line {cue_index} in subtitle source {source_id}")
        llm = self.settings.make_llm("analysis", caller="word_card", source_id=source_id, cue_index=cue_index)
        try:
            translator = CardTranslator(llm, self.profiles.active_learner()[1])
            request = card_request(f"c{cue_index}", term, cue_index, text_by_cue)
            async with self.turns.interactive():  # the learner is waiting: the deck stands aside
                return await translator.translate_one(request)
        finally:
            await llm.aclose()
