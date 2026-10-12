"""Opening video files and remembering where the learner was in them."""

from pathlib import Path

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import NotFound
from controllers.transcription_controller import whisper_track
from repositories import MediaRepository, SubtitleRepository
from services.media import find_subtitle_tracks, fingerprint, probe


class MediaController:
    def __init__(self, sessions: sessionmaker[Session]):
        self.sessions = sessions

    def open(self, path: Path) -> dict:
        """The file's id, saved position and sync offset, and every subtitle track it has."""
        if not path.is_file():
            raise NotFound(f"No such file: {path}")
        media_id = fingerprint(path)
        with self.sessions.begin() as s:
            media = MediaRepository(s).save_opened(media_id, str(path), path.stem)
            transcripts = [whisper_track(t.locator, t.lang) for t in SubtitleRepository(s).whisper_sources(media_id)]
        streams = probe(path).get("streams", [])
        return {
            "media_id": media_id,
            "title": media.title,
            "last_position_ms": media.last_position_ms,
            "subtitle_offset_ms": media.subtitle_offset_ms,
            "subtitle_sources": find_subtitle_tracks(path, streams) + transcripts,
            # The app turns the picture itself; libmpv 0.34 crashes rotating on the CPU path.
            "rotate": next((s["rotate"] for s in streams if s["type"] == "video"), 0),
        }

    def probe(self, path: Path) -> dict:
        if not path.is_file():
            raise NotFound(f"No such file: {path}")
        return probe(path)

    def update(self, media_id: str, **fields):
        """Save `last_position_ms` or `subtitle_offset_ms`."""
        with self.sessions.begin() as s:
            media = MediaRepository(s).get(media_id)
            if media is None:
                raise NotFound("Unknown media id")
            for name, value in fields.items():
                setattr(media, name, value)
