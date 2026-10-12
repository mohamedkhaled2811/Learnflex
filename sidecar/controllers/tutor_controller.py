"""The "ask the tutor" chat: answers stream in, and both sides are kept for follow-up questions."""

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import NotFound
from controllers.profile_controller import ProfileController
from controllers.settings_controller import SettingsController
from jobs.background_job import sse
from repositories import ChatRepository, MediaRepository, SubtitleRepository
from services.llm import LLMError, TurnGate
from services.tutor import HISTORY, question_text, tutor_messages


class TutorController:
    def __init__(self, sessions: sessionmaker[Session], settings: SettingsController,
                 profiles: ProfileController, turns: TurnGate | None = None):
        self.sessions = sessions
        self.settings = settings
        self.profiles = profiles
        self.turns = turns or TurnGate()

    def ask(self, media_id: str, source_id: int | None, position_ms: int, question: str, selection: str | None):
        """SSE events: `{"delta"}` pieces of the answer, then `{"done"}` or `{"error"}`.
        `position_ms` is cue time: the playback position minus the subtitle offset."""
        profile_id, learner = self.profiles.active_learner()
        with self.sessions.begin() as s:
            if MediaRepository(s).get(media_id) is None:
                raise NotFound("Unknown media id")
        llm = self.settings.make_llm("chat", caller="tutor", media_id=media_id)
        with self.sessions.begin() as s:
            media = MediaRepository(s).get(media_id)
            cues = SubtitleRepository(s).cues(source_id, until_ms=position_ms) if source_id is not None else []
            chat = ChatRepository(s)
            messages = tutor_messages(learner, media.title or "", cues, position_ms, question, selection,
                                      chat.recent(profile_id, media_id, HISTORY))
            chat.add(profile_id, media_id, position_ms, "user", question_text(question, selection))

        async def events():
            answer = []
            try:
                async with self.turns.interactive():  # the learner is waiting for this answer
                    async for piece in llm.stream(messages):
                        answer.append(piece)
                        yield sse({"delta": piece})
            except LLMError as e:
                yield sse({"error": str(e)})
                return
            finally:
                await llm.aclose()
            with self.sessions.begin() as s:
                ChatRepository(s).add(profile_id, media_id, position_ms, "assistant", "".join(answer))
            yield sse({"done": True})

        return events()
