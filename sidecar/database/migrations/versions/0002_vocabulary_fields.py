"""Vocabulary gets what the vocabulary screen and review need; review grades get a log.

Revision ID: 0002
Revises: 0001
"""

import sqlalchemy as sa
from alembic import op

revision = "0002"
down_revision = "0001"
branch_labels = None
depends_on = None


def upgrade():
    # Batch mode: SQLite can only add a constraint by copying the table.
    with op.batch_alter_table("vocabulary") as table:
        table.add_column(sa.Column("kind", sa.String, nullable=False, server_default="word"))
        table.add_column(sa.Column("ipa", sa.String))
        table.add_column(sa.Column("source_id", sa.Integer))
        table.add_column(sa.Column("cue_index", sa.Integer))
        table.create_foreign_key("fk_vocabulary_source", "subtitle_sources", ["source_id"], ["id"])
        table.create_unique_constraint("uq_vocabulary_lemma", ["profile_id", "lang", "lemma"])
    op.create_table(
        "review_log",
        sa.Column("id", sa.Integer, primary_key=True),
        sa.Column("vocabulary_id", sa.Integer, sa.ForeignKey("vocabulary.id"), nullable=False),
        sa.Column("rating", sa.String, nullable=False),
        sa.Column("reviewed_at", sa.Integer, nullable=False),
    )
    op.create_index("ix_review_log_vocabulary_id", "review_log", ["vocabulary_id"])


def downgrade():
    op.drop_table("review_log")
    with op.batch_alter_table("vocabulary") as table:
        table.drop_constraint("uq_vocabulary_lemma", type_="unique")
        table.drop_constraint("fk_vocabulary_source", type_="foreignkey")
        for column in ("cue_index", "source_id", "ipa", "kind"):
            table.drop_column(column)
