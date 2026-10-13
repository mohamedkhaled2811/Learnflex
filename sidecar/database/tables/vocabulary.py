from sqlalchemy import ForeignKey, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column

from .base import Base


class VocabularyEntry(Base):
    """A word the learner saved. It copies the card's text, so it outlives the deck it came from."""

    __tablename__ = "vocabulary"
    __table_args__ = (UniqueConstraint("profile_id", "lang", "lemma", name="uq_vocabulary_lemma"),)

    id: Mapped[int] = mapped_column(primary_key=True)
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id"))
    term: Mapped[str]
    lemma: Mapped[str]
    lang: Mapped[str]
    kind: Mapped[str] = mapped_column(server_default="word")  # "word" | "phrasal_verb" | "idiom" | "slang" | "expression"
    translation: Mapped[str]
    explanation: Mapped[str]
    ipa: Mapped[str | None]
    sentence: Mapped[str]
    media_id: Mapped[str | None] = mapped_column(ForeignKey("media.id"))
    source_id: Mapped[int | None] = mapped_column(ForeignKey("subtitle_sources.id"))
    cue_index: Mapped[int | None]
    start_ms: Mapped[int | None]
    end_ms: Mapped[int | None]
    notes: Mapped[str | None]
    fsrs_state: Mapped[str | None]  # JSON of fsrs.Card.to_dict(); None until the first review
    due_at: Mapped[int | None]  # Unix seconds; None means due now
    created_at: Mapped[int]  # Unix seconds


class ReviewLog(Base):
    """One review grade, kept so FSRS parameters can be fitted to the learner later."""

    __tablename__ = "review_log"

    id: Mapped[int] = mapped_column(primary_key=True)
    vocabulary_id: Mapped[int] = mapped_column(ForeignKey("vocabulary.id"), index=True)
    rating: Mapped[str]  # "again" | "hard" | "good" | "easy"
    reviewed_at: Mapped[int]  # Unix seconds
