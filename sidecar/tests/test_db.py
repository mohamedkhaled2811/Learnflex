import sqlite3

import pytest

from db import migrate

TABLES = {
    "profiles", "media", "subtitle_sources", "cues", "analyses", "cards",
    "card_occurrences", "word_status", "vocabulary", "chat_messages", "settings", "analysis_steps",
}


def tables(path):
    with sqlite3.connect(path) as conn:
        return {r[0] for r in conn.execute("SELECT name FROM sqlite_master WHERE type = 'table'")}


def test_new_database_gets_full_schema(tmp_path):
    db = tmp_path / "data" / "learnflex.sqlite"
    assert migrate(db) == 2
    assert tables(db) == TABLES


def test_migrate_twice_is_a_no_op(tmp_path):
    db = tmp_path / "learnflex.sqlite"
    migrate(db)
    assert migrate(db) == 2


def test_migrations_run_in_number_order(tmp_path):
    (tmp_path / "m").mkdir()
    # 10 sorts before 2 as text; it depends on table b from migration 2.
    (tmp_path / "m" / "10_c.sql").write_text("CREATE TABLE c (x REFERENCES b(x));")
    (tmp_path / "m" / "2_b.sql").write_text("INSERT INTO a VALUES (1); CREATE TABLE b (x);")
    (tmp_path / "m" / "1_a.sql").write_text("CREATE TABLE a (x);")
    db = tmp_path / "t.sqlite"
    assert migrate(db, tmp_path / "m") == 10
    assert tables(db) == {"a", "b", "c"}


def test_failed_migration_rolls_back_and_keeps_version(tmp_path):
    (tmp_path / "m").mkdir()
    (tmp_path / "m" / "1_a.sql").write_text("CREATE TABLE a (x);")
    (tmp_path / "m" / "2_bad.sql").write_text("CREATE TABLE b (x); NOT SQL;")
    db = tmp_path / "t.sqlite"
    with pytest.raises(sqlite3.Error):
        migrate(db, tmp_path / "m")
    assert tables(db) == {"a"}
    with sqlite3.connect(db) as conn:
        assert conn.execute("PRAGMA user_version").fetchone()[0] == 1
