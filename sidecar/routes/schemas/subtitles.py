from typing import Literal

from pydantic import BaseModel


class LoadSubtitles(BaseModel):
    media_id: str
    kind: Literal["external", "embedded", "whisper"]
    locator: str  # file path, the stream index for embedded tracks, or the model size for whisper
    codec: str
    lang: str | None = None


class StartTranscription(BaseModel):
    media_id: str
