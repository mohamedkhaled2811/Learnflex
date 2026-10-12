from pydantic import BaseModel


class AskTutor(BaseModel):
    media_id: str
    source_id: int | None = None  # None: no subtitles loaded, so no transcript
    position_ms: int  # cue time: playback position minus the subtitle offset
    question: str
    selection: str | None = None
