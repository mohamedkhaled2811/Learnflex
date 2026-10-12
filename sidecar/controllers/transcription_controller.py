"""Speech-recognition subtitles, made in the background and stored as a subtitle source."""

from pathlib import Path

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import NotFound
from controllers.profile_controller import ProfileController
from controllers.settings_controller import SettingsController
from jobs import BackgroundJob, event_stream
from repositories import MediaRepository, SubtitleRepository
from services import speech


def whisper_content_hash(media_id: str, size: str, lang: str) -> str:
    return f"whisper:{media_id}:{size}:{lang}"


def whisper_track(size: str, lang: str) -> dict:
    """How a transcript appears in a file's subtitle track list."""
    return {"kind": "whisper", "locator": size, "lang": lang, "codec": "whisper",
            "title": f"Speech recognition ({size})", "image": False}


class TranscriptionController:
    def __init__(self, sessions: sessionmaker[Session], models_dir: Path, settings: SettingsController,
                 profiles: ProfileController):
        self.sessions = sessions
        self.models_dir = models_dir
        self.settings = settings
        self.profiles = profiles
        self.jobs: dict[str, BackgroundJob] = {}  # by media id

    def start(self, media_id: str) -> dict:
        """`done` with the track if this file is already transcribed with this model and language,
        otherwise starts (or keeps) the job: progress at `events(media_id)`."""
        size = self.settings.load()["whisper_model"]
        lang = self.profiles.active_learner()[1].target_lang
        with self.sessions.begin() as s:
            media = MediaRepository(s).get(media_id)
            if media is None:
                raise NotFound("Unknown media id")
            if SubtitleRepository(s).has_content_hash(whisper_content_hash(media_id, size, lang)):
                return {"status": "done", "source": whisper_track(size, lang)}
        if media_id not in self.jobs:
            job = self.jobs[media_id] = BackgroundJob(f"transcription of {media_id}")
            video = Path(media.path)

            async def work(publish):
                cues = await speech.transcribe(video, size, lang, self.models_dir, publish)
                with self.sessions.begin() as s:
                    SubtitleRepository(s).add_source(media_id, "whisper", lang, size,
                                                     whisper_content_hash(media_id, size, lang), cues)
                job.final["source"] = whisper_track(size, lang)

            job.start(work).add_done_callback(lambda _: self.jobs.pop(media_id, None))
        return {"status": "running"}

    def events(self, media_id: str):
        return event_stream(self.jobs.get(media_id), {"type": "status", "status": "idle"})

    def cancel(self, media_id: str):
        if media_id in self.jobs:
            self.jobs[media_id].task.cancel()
