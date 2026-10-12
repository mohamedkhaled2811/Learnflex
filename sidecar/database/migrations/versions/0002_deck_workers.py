"""One row per deck being built, so two sidecar processes cannot build it twice.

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
    op.create_table(
        "deck_workers",
        sa.Column("deck_id", sa.Integer, sa.ForeignKey("decks.id"), primary_key=True),
        sa.Column("instance_id", sa.String, nullable=False),
        sa.Column("pid", sa.Integer, nullable=False),
        sa.Column("heartbeat_ms", sa.Integer, nullable=False),
    )


def downgrade():
    op.drop_table("deck_workers")
