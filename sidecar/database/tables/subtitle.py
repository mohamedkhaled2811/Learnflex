from sqlalchemy import ForeignKey
from sqlalchemy.orm import Mapped, mapped_column

from .base import Base


class SubtitleSource(Base):
    """One subtitle track of a video: a file next to it, a track inside it, or speech recognition."""

    __tablename__ = "subtitle_sources"

    id: Mapped[int] = mapped_column(primary_key=True)
    media_id: Mapped[str] = mapped_column(ForeignKey("media.id"))
    kind: Mapped[str]  # "external" | "embedded" | "whisper"
    lang: Mapped[str | None]
    locator: Mapped[str]  # file path, stream index, or Whisper model size
    content_hash: Mapped[str]  # changes when the subtitle text changes


class Cue(Base):
    """One subtitle line."""

    __tablename__ = "cues"

    source_id: Mapped[int] = mapped_column(ForeignKey("subtitle_sources.id"), primary_key=True)
    idx: Mapped[int] = mapped_column(primary_key=True)  # 0-based, in start-time order
    start_ms: Mapped[int]
    end_ms: Mapped[int]
    text: Mapped[str]  # display text, tags removed
    raw_text: Mapped[str]  # as in the file
    words_json: Mapped[str | None]  # JSON word timings, speech recognition only
