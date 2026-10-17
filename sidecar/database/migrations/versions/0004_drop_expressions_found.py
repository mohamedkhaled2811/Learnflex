"""Deck chunks no longer record whether their expressions were found: decks are words only.

Revision ID: 0004
Revises: 0003
"""

import sqlalchemy as sa
from alembic import op

revision = "0004"
down_revision = "0003"
branch_labels = None
depends_on = None


def upgrade():
    op.drop_column("deck_chunks", "expressions_found")


def downgrade():
    op.add_column("deck_chunks", sa.Column("expressions_found", sa.Boolean, nullable=False,
                                           server_default=sa.true()))
