"""The first schema. Seeds the first profile.

Revision ID: 0001
Revises:
"""

import sqlalchemy as sa
from alembic import op

revision = "0001"
down_revision = None
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "profiles",
        sa.Column("id", sa.Integer, primary_key=True),
        sa.Column("name", sa.String, nullable=False),
        sa.Column("native_lang", sa.String, nullable=False),
        sa.Column("target_lang", sa.String, nullable=False),
        sa.Column("level", sa.String, nullable=False),
        sa.Column("created_at", sa.Integer, nullable=False),
    )
    op.create_table(
        "media",
        sa.Column("id", sa.String, primary_key=True),
        sa.Column("path", sa.String, nullable=False),
        sa.Column("title", sa.String),
        sa.Column("duration_ms", sa.Integer),
        sa.Column("last_position_ms", sa.Integer, server_default="0"),
        sa.Column("subtitle_offset_ms", sa.Integer, server_default="0"),
        sa.Column("created_at", sa.Integer, nullable=False),
    )
    op.create_table(
        "settings",
        sa.Column("key", sa.String, primary_key=True),
        sa.Column("value", sa.String, nullable=False),
    )
    op.create_table(
        "subtitle_sources",
        sa.Column("id", sa.Integer, primary_key=True),
        sa.Column("media_id", sa.String, sa.ForeignKey("media.id"), nullable=False),
        sa.Column("kind", sa.String, nullable=False),
        sa.Column("lang", sa.String),
        sa.Column("locator", sa.String, nullable=False),
        sa.Column("content_hash", sa.String, nullable=False),
    )
    op.create_table(
        "cues",
        sa.Column("source_id", sa.Integer, sa.ForeignKey("subtitle_sources.id"), primary_key=True),
        sa.Column("idx", sa.Integer, primary_key=True),
        sa.Column("start_ms", sa.Integer, nullable=False),
        sa.Column("end_ms", sa.Integer, nullable=False),
        sa.Column("text", sa.String, nullable=False),
        sa.Column("raw_text", sa.String, nullable=False),
        sa.Column("words_json", sa.String),
    )
    op.create_table(
        "word_status",
        sa.Column("profile_id", sa.Integer, sa.ForeignKey("profiles.id"), primary_key=True),
        sa.Column("lang", sa.String, primary_key=True),
        sa.Column("lemma", sa.String, primary_key=True),
        sa.Column("status", sa.String, nullable=False),
        sa.Column("updated_at", sa.Integer, nullable=False),
    )
    op.create_table(
        "vocabulary",
        sa.Column("id", sa.Integer, primary_key=True),
        sa.Column("profile_id", sa.Integer, sa.ForeignKey("profiles.id"), nullable=False),
        sa.Column("term", sa.String, nullable=False),
        sa.Column("lemma", sa.String, nullable=False),
        sa.Column("lang", sa.String, nullable=False),
        sa.Column("translation", sa.String, nullable=False),
        sa.Column("explanation", sa.String, nullable=False),
        sa.Column("sentence", sa.String, nullable=False),
        sa.Column("media_id", sa.String, sa.ForeignKey("media.id")),
        sa.Column("start_ms", sa.Integer),
        sa.Column("end_ms", sa.Integer),
        sa.Column("notes", sa.String),
        sa.Column("fsrs_state", sa.String),
        sa.Column("due_at", sa.Integer),
        sa.Column("created_at", sa.Integer, nullable=False),
    )
    op.create_table(
        "chat_messages",
        sa.Column("id", sa.Integer, primary_key=True),
        sa.Column("profile_id", sa.Integer, sa.ForeignKey("profiles.id"), nullable=False),
        sa.Column("media_id", sa.String, sa.ForeignKey("media.id"), nullable=False),
        sa.Column("position_ms", sa.Integer, nullable=False),
        sa.Column("role", sa.String, nullable=False),
        sa.Column("content", sa.String, nullable=False),
        sa.Column("created_at", sa.Integer, nullable=False),
    )
    op.create_table(
        "decks",
        sa.Column("id", sa.Integer, primary_key=True),
        sa.Column("profile_id", sa.Integer, sa.ForeignKey("profiles.id"), nullable=False),
        sa.Column("source_id", sa.Integer, sa.ForeignKey("subtitle_sources.id"), nullable=False),
        sa.Column("cache_key", sa.String, nullable=False, unique=True),
        sa.Column("model", sa.String, nullable=False),
        sa.Column("prompt_version", sa.Integer, nullable=False),
        sa.Column("status", sa.String, nullable=False),
        sa.Column("content_word_count", sa.Integer),
        sa.Column("created_at", sa.Integer, nullable=False),
    )
    op.create_table(
        "deck_chunks",
        sa.Column("deck_id", sa.Integer, sa.ForeignKey("decks.id"), primary_key=True),
        sa.Column("idx", sa.Integer, primary_key=True),
        sa.Column("first_cue_idx", sa.Integer, nullable=False),
        sa.Column("end_cue_idx", sa.Integer, nullable=False),
        sa.Column("expressions_found", sa.Boolean, nullable=False),
    )
    op.create_table(
        "cards",
        sa.Column("id", sa.Integer, primary_key=True),
        sa.Column("deck_id", sa.Integer, sa.ForeignKey("decks.id"), nullable=False, index=True),
        sa.Column("chunk_idx", sa.Integer, nullable=False),
        sa.Column("term", sa.String, nullable=False),
        sa.Column("lemma", sa.String, nullable=False),
        sa.Column("type", sa.String, nullable=False),
        sa.Column("first_cue_idx", sa.Integer, nullable=False),
        sa.Column("translation_status", sa.String, nullable=False),
        sa.Column("translation", sa.String),
        sa.Column("meaning_in_context", sa.String),
        sa.Column("explanation", sa.String),
        sa.Column("example", sa.String),
        sa.Column("ipa", sa.String),
        sa.Column("register", sa.String),
        sa.Column("difficulty", sa.String),
        sa.UniqueConstraint("deck_id", "lemma"),
    )
    op.create_table(
        "card_occurrences",
        sa.Column("card_id", sa.Integer, sa.ForeignKey("cards.id"), primary_key=True),
        sa.Column("cue_idx", sa.Integer, primary_key=True),
    )
    op.create_table(
        "deck_rare_lemmas",
        sa.Column("deck_id", sa.Integer, sa.ForeignKey("decks.id"), primary_key=True),
        sa.Column("lemma", sa.String, primary_key=True),
        sa.Column("occurrence_count", sa.Integer, nullable=False),
    )

    profiles = sa.table("profiles", *(sa.column(c) for c in ("id", "name", "native_lang", "target_lang", "level", "created_at")))
    op.bulk_insert(profiles, [{"id": 1, "name": "Me", "native_lang": "ar", "target_lang": "en", "level": "B1", "created_at": 0}])


def downgrade():
    for table in ("deck_rare_lemmas", "card_occurrences", "cards", "deck_chunks", "decks", "chat_messages",
                  "vocabulary", "word_status", "cues", "subtitle_sources", "settings", "media", "profiles"):
        op.drop_table(table)
