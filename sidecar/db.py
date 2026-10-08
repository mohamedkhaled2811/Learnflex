"""SQLite access and the migration runner.

Migrations are `migrations/NNN_name.sql`, applied in number order. The schema
version lives in `PRAGMA user_version`, so each file runs exactly once.
"""

import sqlite3
from contextlib import contextmanager
from pathlib import Path

MIGRATIONS = Path(__file__).parent / "migrations"


def connect(path: Path) -> sqlite3.Connection:
    conn = sqlite3.connect(path)
    conn.execute("PRAGMA foreign_keys = ON")
    return conn


@contextmanager
def session(path: Path):
    """A connection that commits on success, rolls back on error, and always closes."""
    conn = connect(path)
    try:
        with conn:
            yield conn
    finally:
        conn.close()


def migrate(path: Path, migrations: Path = MIGRATIONS) -> int:
    """Create the database if needed and apply pending migrations. Returns the new version."""
    path.parent.mkdir(parents=True, exist_ok=True)
    conn = connect(path)
    try:
        version = conn.execute("PRAGMA user_version").fetchone()[0]
        for file in sorted(migrations.glob("*.sql"), key=lambda f: int(f.name.split("_")[0])):
            number = int(file.name.split("_")[0])
            if number <= version:
                continue
            try:
                conn.executescript(f"BEGIN;\n{file.read_text()}\nPRAGMA user_version = {number};\nCOMMIT;")
            except sqlite3.Error:
                conn.rollback()
                raise
            version = number
        return version
    finally:
        conn.close()
