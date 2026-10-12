from sqlalchemy import ForeignKey, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column

from .base import Base


class Deck(Base):
    """The cards prepared for one subtitle source, for one learner and one model."""

    __tablename__ = "decks"

    id: Mapped[int] = mapped_column(primary_key=True)
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id"))
    source_id: Mapped[int] = mapped_column(ForeignKey("subtitle_sources.id"))
    cache_key: Mapped[str] = mapped_column(unique=True)  # controllers.deck_controller.cache_key
    model: Mapped[str]
    prompt_version: Mapped[int]
    status: Mapped[str]  # "running" | "done" | "failed" | "cancelled"
    content_word_count: Mapped[int | None]  # None until words are picked
    created_at: Mapped[int]  # Unix seconds


class DeckWorker(Base):
    """Which sidecar process is building a deck right now.

    A hot restart can leave the previous sidecar running against the same database; without this row
    both processes would resume the same deck and send the same batches. The row is the claim, and its
    heartbeat says whether the owner is still alive (a stale one is taken over).
    """

    __tablename__ = "deck_workers"

    deck_id: Mapped[int] = mapped_column(ForeignKey("decks.id"), primary_key=True)
    instance_id: Mapped[str]
    pid: Mapped[int]
    heartbeat_ms: Mapped[int]


class DeckChunk(Base):
    """A run of consecutive cues; the deck builder translates one chunk at a time."""

    __tablename__ = "deck_chunks"

    deck_id: Mapped[int] = mapped_column(ForeignKey("decks.id"), primary_key=True)
    idx: Mapped[int] = mapped_column(primary_key=True)
    first_cue_idx: Mapped[int]
    end_cue_idx: Mapped[int]  # exclusive
    expressions_found: Mapped[bool] = mapped_column(default=False)


class Card(Base):
    """A word or expression worth learning. Created untranslated; the card text is filled in later."""

    __tablename__ = "cards"
    __table_args__ = (UniqueConstraint("deck_id", "lemma"),)

    id: Mapped[int] = mapped_column(primary_key=True)
    deck_id: Mapped[int] = mapped_column(ForeignKey("decks.id"), index=True)
    chunk_idx: Mapped[int]
    term: Mapped[str]  # as written in its first line
    lemma: Mapped[str]
    type: Mapped[str]  # "word" | "phrasal_verb" | "idiom" | "slang" | "expression"
    first_cue_idx: Mapped[int]
    translation_status: Mapped[str] = mapped_column(default="pending")  # pending | translated | dropped | failed
    translation: Mapped[str | None]
    meaning_in_context: Mapped[str | None]
    explanation: Mapped[str | None]
    example: Mapped[str | None]
    ipa: Mapped[str | None]
    register: Mapped[str | None]
    difficulty: Mapped[str | None]


class CardOccurrence(Base):
    """A line the card's term is heard in."""

    __tablename__ = "card_occurrences"

    card_id: Mapped[int] = mapped_column(ForeignKey("cards.id"), primary_key=True)
    cue_idx: Mapped[int] = mapped_column(primary_key=True)


class DeckRareLemma(Base):
    """How often a rare lemma is heard in the deck's source, for the comprehension estimate."""

    __tablename__ = "deck_rare_lemmas"

    deck_id: Mapped[int] = mapped_column(ForeignKey("decks.id"), primary_key=True)
    lemma: Mapped[str] = mapped_column(primary_key=True)
    occurrence_count: Mapped[int]
