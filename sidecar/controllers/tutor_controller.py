"""The "ask the tutor" chat: answers stream in, and both sides are kept for follow-up questions."""

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import NotFound
from controllers.profile_controller import ProfileController
from controllers.settings_controller import SettingsController
from jobs.background_job import sse
from repositories import ChatRepository, MediaRepository, SubtitleRepository
from services.llm import LLMError
from services.tutor import HISTORY, question_text, tutor_messages


class TutorController:
    def __init__(self, sessions: sessionmaker[Session], settings: SettingsController, profiles: ProfileController):
        self.sessions = sessions
        self.settings = settings
        self.profiles = profiles

    def ask(self, media_id: str, source_id: int | None, position_ms: int, question: str, selection: str | None,
            context_cues: list[dict] | None = None):
        """SSE events: `{"delta"}` pieces of the answer, then `{"done"}` or `{"error"}`.
        `position_ms` is cue time: the playback position minus the subtitle offset.
        A non-empty `context_cues` is the transcript, exactly as supplied; empty
        keeps the legacy reconstruction from the stored cues up to `position_ms`."""
        profile_id, learner = self.profiles.active_learner()
        with self.sessions.begin() as s:
            if MediaRepository(s).get(media_id) is None:
                raise NotFound("Unknown media id")
        llm = self.settings.make_llm("chat")
        supplied = list(context_cues or [])
        with self.sessions.begin() as s:
            media = MediaRepository(s).get(media_id)
            cues = [] if supplied or source_id is None else SubtitleRepository(s).cues(source_id, until_ms=position_ms)
            chat = ChatRepository(s)
            messages = tutor_messages(learner, media.title or "", cues, position_ms, question, selection,
                                      chat.recent(profile_id, media_id, HISTORY), context_cues=supplied)
            chat.add(profile_id, media_id, position_ms, "user", question_text(question, selection))

        async def events():
            answer = []
            try:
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
