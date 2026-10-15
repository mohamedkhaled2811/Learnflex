from sqlalchemy.orm import Mapped, mapped_column

from .base import Base


class Media(Base):
    """A video file, identified by its content, so renaming or moving it keeps its data."""

    __tablename__ = "media"

    id: Mapped[str] = mapped_column(primary_key=True)  # services.media.fingerprint
    path: Mapped[str]  # where it was last opened from
    title: Mapped[str | None]
    duration_ms: Mapped[int | None]
    last_position_ms: Mapped[int | None] = mapped_column(default=0)  # nullable: the first schema allowed it
    subtitle_offset_ms: Mapped[int | None] = mapped_column(default=0)
    created_at: Mapped[int]  # Unix milliseconds
    opened_at: Mapped[int | None]  # Unix milliseconds; the library resumes the last one opened
    watched: Mapped[bool] = mapped_column(default=False)  # played to the end at least once
