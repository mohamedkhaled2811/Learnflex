"""Loading a subtitle track into cues, parsed once and then read back from the database."""

import hashlib
from pathlib import Path

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import Invalid, NotFound
from controllers.transcription_controller import whisper_content_hash
from repositories import MediaRepository, SubtitleRepository
from services.media import probe
from services.subtitles import extract_track, parse_subtitles

FRAME_BASED = ("sub", "microdvd")  # times are frame numbers, so the video's frame rate is needed


class SubtitleController:
    def __init__(self, sessions: sessionmaker[Session]):
        self.sessions = sessions

    def load(self, media_id: str, kind: str, locator: str, codec: str, lang: str | None) -> dict:
        """{"source_id", "cues"} for one track. `locator`: file path, stream index, or Whisper model size."""
        with self.sessions.begin() as s:
            media = MediaRepository(s).get(media_id)
        if media is None:
            raise NotFound("Unknown media id")

        data = None
        if kind == "whisper":
            content_hash = whisper_content_hash(media_id, locator, lang or "")
        elif kind == "external":
            path = Path(locator)
            if not path.is_file():
                raise NotFound(f"No such file: {path}")
            data = path.read_bytes()
            content_hash = hashlib.sha256(data).hexdigest()
        else:
            content_hash = f"{media_id}:{locator}"  # an embedded track only changes with the file

        with self.sessions.begin() as s:
            repo = SubtitleRepository(s)
            if stored := repo.find_source(media_id, kind, locator, content_hash):
                return {"source_id": stored.id, "cues": repo.cues(stored.id)}
        if kind == "whisper":
            raise NotFound("No speech-recognition subtitles for this file yet")

        video = Path(media.path)
        try:
            if data is None:
                data = extract_track(video, int(locator), codec)
            fps = None
            if codec in FRAME_BASED:
                fps = next((s["fps"] for s in probe(video).get("streams", []) if s["type"] == "video" and s["fps"]), None)
            cues = parse_subtitles(data, **({"fps": fps} if fps else {}))
        except (RuntimeError, ValueError) as e:
            raise Invalid(f"Can't read these subtitles: {e}") from None

        # ponytail: an edited external file gets a new source; the old one stays for decks that point at it.
        with self.sessions.begin() as s:
            source = SubtitleRepository(s).add_source(media_id, kind, lang, locator, content_hash, cues)
        return {"source_id": source.id, "cues": cues}
