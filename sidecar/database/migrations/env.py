"""Alembic entry point. `database.migrate.upgrade` passes the connection in `config.attributes`."""

from alembic import context

from database.tables import Base

context.configure(connection=context.config.attributes["connection"], target_metadata=Base.metadata,
                  render_as_batch=True)  # SQLite can only change columns by copying the table
with context.begin_transaction():
    context.run_migrations()
