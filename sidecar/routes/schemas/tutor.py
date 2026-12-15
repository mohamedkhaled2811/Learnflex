from pydantic import BaseModel, Field


class ContextCue(BaseModel):
    index: int
    start_ms: int
    end_ms: int
    text: str
    speaker: str | None = None


class AskTutor(BaseModel):
    media_id: str
    source_id: int | None = None  # None: no subtitles loaded, so no transcript
    position_ms: int  # cue time: playback position minus the subtitle offset
    question: str
    selection: str | None = None
    # Lines around the one on screen at ask time, in cue order, assembled by the
    # app. Empty/absent: the sidecar reconstructs its legacy transcript window.
    context_cues: list[ContextCue] = Field(default_factory=list)
