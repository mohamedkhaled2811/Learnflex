"""Media remembers when it was last opened and whether it was watched to the end, for the library.

Revision ID: 0003
Revises: 0002
"""

import sqlalchemy as sa
from alembic import op

revision = "0003"
down_revision = "0002"
branch_labels = None
depends_on = None


def upgrade():
    # Plain ADD COLUMN, not batch mode: batch copies and drops `media`, which other tables reference,
    # and with foreign keys on that drop fails. An earlier failed run of the batch version left this behind.
    op.execute("DROP TABLE IF EXISTS _alembic_tmp_media")
    op.add_column("media", sa.Column("opened_at", sa.Integer))
    op.add_column("media", sa.Column("watched", sa.Boolean, nullable=False, server_default=sa.false()))


def downgrade():
    op.drop_column("media", "watched")
    op.drop_column("media", "opened_at")
