"""Database connection. Any SQLAlchemy URL works; the app uses SQLite in its data folder."""

from sqlalchemy import Engine, create_engine, event
from sqlalchemy.orm import Session, sessionmaker


def make_engine(url: str) -> Engine:
    engine = create_engine(url)
    if engine.dialect.name == "sqlite":
        # SQLite ignores foreign keys unless asked, per connection.
        event.listen(engine, "connect", lambda conn, _: conn.execute("PRAGMA foreign_keys = ON"))
    return engine


def make_sessions(engine: Engine) -> sessionmaker[Session]:
    """`with sessions.begin() as s:` commits on success and rolls back on error."""
    return sessionmaker(engine, expire_on_commit=False)


def sqlite_url(path) -> str:
    return f"sqlite:///{path}"
