"""Loading a subtitle track into cues, parsed once and then read back from the database.

An embedded track is read in the background, a window of the film at a time, so it is answered as it is
read: `ready` is false until every line is stored, and the cues so far come with it.
"""

import hashlib
import threading
from pathlib import Path

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import Invalid, NotFound
from controllers.transcription_controller import whisper_content_hash
from repositories import MediaRepository, SubtitleRepository
from services.media import probe
from services.subtitles import parse_subtitles, read_track

FRAME_BASED = ("sub", "microdvd")  # times are frame numbers, so the video's frame rate is needed


def _subtitle_fps(info: dict, codec: str) -> float | None:
    if codec not in FRAME_BASED:
        return None
    return next((stream["fps"] for stream in info.get("streams", [])
                 if stream["type"] == "video" and stream["fps"]), None)


class _Reading:
    """One embedded track being read in the background: the cues so far, and how far into the film they go."""

    def __init__(self):
        self.cues: list[dict] = []
        self.progress = 0.0
        self.read_through_ms: int | None = None
        self.ready = False
        self.source_id: int | None = None
        self.error: str | None = None
        self.lock = threading.Lock()

    def advance(self, cues: list[dict], progress: float, read_through_ms: int | None):
        with self.lock:
            self.cues, self.progress = cues, progress
            self.read_through_ms = read_through_ms

    def finish(self, source_id: int):
        with self.lock:
            self.ready, self.source_id = True, source_id

    def fail(self, message: str):
        with self.lock:
            self.error = message

    def snapshot(self, since: int) -> dict:
        with self.lock:
            return {"source_id": self.source_id, "cues": self.cues[since:], "ready": self.ready,
                    "progress": self.progress, "read_through_ms": self.read_through_ms}


class SubtitleController:
    def __init__(self, sessions: sessionmaker[Session]):
        self.sessions = sessions
        self.reading: dict[tuple[str, str], _Reading] = {}  # by media id and stream index
        self.lock = threading.Lock()

    def load(self, media_id: str, kind: str, locator: str, codec: str, lang: str | None, since: int = 0) -> dict:
        """{"source_id", "cues", "ready", "progress"} for one track. `locator`: file path, stream index, or
        Whisper model size. `since` skips the cues the caller already has."""
        with self.sessions.begin() as s:
            media = MediaRepository(s).get(media_id)
        if media is None:
            raise NotFound("Unknown media id")
        if kind == "whisper":
            content_hash = whisper_content_hash(media_id, locator, lang or "")
            stored = self._stored(media_id, kind, locator, content_hash, since)
            if stored is None:
                raise NotFound("No speech-recognition subtitles for this file yet")
            return stored
        if kind == "external":
            return self._load_file(media_id, Path(locator), Path(media.path), codec, lang, since)
        return self._load_embedded(media_id, locator, codec, lang, since)

    def _stored(self, media_id: str, kind: str, locator: str, content_hash: str, since: int) -> dict | None:
        """The track as it was read and stored before, or None when it has never been read."""
        with self.sessions.begin() as s:
            repo = SubtitleRepository(s)
            source = repo.find_source(media_id, kind, locator, content_hash)
            if source is None:
                return None
            return {"source_id": source.id, "cues": repo.cues(source.id)[since:], "ready": True,
                    "progress": 1.0, "read_through_ms": None}

    def _load_file(self, media_id: str, path: Path, video: Path, codec: str, lang: str | None, since: int) -> dict:
        """A file beside the film: read and parsed here, as it is small enough to answer in one go."""
        if not path.is_file():
            raise NotFound(f"No such file: {path}")
        data = path.read_bytes()
        content_hash = hashlib.sha256(data).hexdigest()
        if stored := self._stored(media_id, "external", str(path), content_hash, since):
            return stored
        try:
            fps = _subtitle_fps(probe(video), codec) if codec in FRAME_BASED else None
            cues = parse_subtitles(data, **({"fps": fps} if fps else {}))
        except (RuntimeError, ValueError) as e:
            raise Invalid(f"Can't read these subtitles: {e}") from None
        # ponytail: an edited external file gets a new source; the old one stays for decks that point at it.
        with self.sessions.begin() as s:
            source = SubtitleRepository(s).add_source(media_id, "external", lang, str(path), content_hash, cues)
        return {"source_id": source.id, "cues": cues[since:], "ready": True,
                "progress": 1.0, "read_through_ms": None}

    def _load_embedded(self, media_id: str, locator: str, codec: str, lang: str | None, since: int) -> dict:
        """A track inside the film: read in the background, and answered as far as it has got."""
        content_hash = f"{media_id}:{locator}"  # an embedded track only changes with the file
        if stored := self._stored(media_id, "embedded", locator, content_hash, since):
            return stored
        state = self._reading(media_id, locator, codec, lang, content_hash)
        if state.error:
            with self.lock:  # read once more only when someone asks again, not on every poll
                self.reading.pop((media_id, locator), None)
            raise Invalid(f"Can't read these subtitles: {state.error}")
        return state.snapshot(since)

    def _reading(self, media_id: str, locator: str, codec: str, lang: str | None, content_hash: str) -> _Reading:
        """The read of one track, started if it is not running."""
        with self.lock:
            if state := self.reading.get((media_id, locator)):
                return state
            state = self.reading[(media_id, locator)] = _Reading()
        threading.Thread(target=self._read, args=(media_id, locator, codec, lang, content_hash, state),
                         daemon=True).start()
        return state

    def _read(self, media_id: str, locator: str, codec: str, lang: str | None, content_hash: str,
              state: _Reading):
        try:
            with self.sessions.begin() as s:
                video = Path(MediaRepository(s).get(media_id).path)
            info = probe(video)
            duration = round(info["duration_s"] * 1000) if info.get("duration_s") else None
            fps = _subtitle_fps(info, codec)
            cues = read_track(video, int(locator), codec, duration, fps=fps, publish=state.advance)
            with self.sessions.begin() as s:
                source = SubtitleRepository(s).add_source(media_id, "embedded", lang, locator, content_hash, cues)
            state.finish(source.id)
        except Exception as e:  # a bad file is reported on the next load, not raised in this thread
            state.fail(str(e))
        finally:
            with self.lock:
                if self.reading.get((media_id, locator)) is state and state.ready:
                    self.reading.pop((media_id, locator), None)  # the stored cues answer from here on
