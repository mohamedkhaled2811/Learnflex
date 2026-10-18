from typing import Literal

from pydantic import BaseModel


class LoadSubtitles(BaseModel):
    media_id: str
    kind: Literal["external", "embedded", "whisper"]
    locator: str  # file path, the stream index for embedded tracks, or the model size for whisper
    codec: str
    lang: str | None = None
    since: int = 0  # the cues the caller already has, so a track still being read answers only the new ones


class StartTranscription(BaseModel):
    media_id: str
