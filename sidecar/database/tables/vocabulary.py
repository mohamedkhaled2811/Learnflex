from sqlalchemy import ForeignKey
from sqlalchemy.orm import Mapped, mapped_column

from .base import Base


class VocabularyEntry(Base):
    """A word the learner saved, with the line it came from. Used by review (phase 3)."""

    __tablename__ = "vocabulary"

    id: Mapped[int] = mapped_column(primary_key=True)
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id"))
    term: Mapped[str]
    lemma: Mapped[str]
    lang: Mapped[str]
    translation: Mapped[str]
    explanation: Mapped[str]
    sentence: Mapped[str]
    media_id: Mapped[str | None] = mapped_column(ForeignKey("media.id"))
    start_ms: Mapped[int | None]
    end_ms: Mapped[int | None]
    notes: Mapped[str | None]
    fsrs_state: Mapped[str | None]  # JSON
    due_at: Mapped[int | None]
    created_at: Mapped[int]
