from sqlalchemy import ForeignKey
from sqlalchemy.orm import Mapped, mapped_column

from .base import Base


class WordStatus(Base):
    """Whether a learner knows a lemma: set by the quiz, "I know this" and reviews."""

    __tablename__ = "word_status"

    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id"), primary_key=True)
    lang: Mapped[str] = mapped_column(primary_key=True)
    lemma: Mapped[str] = mapped_column(primary_key=True)
    status: Mapped[str]  # "unknown" | "learning" | "known"
    updated_at: Mapped[int]  # Unix seconds
