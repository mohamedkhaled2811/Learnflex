from pathlib import Path

from alembic.autogenerate import compare_metadata
from alembic.migration import MigrationContext
from sqlalchemy import inspect

from database.engine import make_engine, sqlite_url
from database.migrate import upgrade
from database.tables import Base


def migrated(path: Path):
    engine = make_engine(sqlite_url(path))
    upgrade(engine)
    return engine


def test_new_database_has_every_table_and_a_profile(tmp_path):
    engine = migrated(tmp_path / "new.sqlite")
    assert set(inspect(engine).get_table_names()) == set(Base.metadata.tables) | {"alembic_version"}
    with engine.connect() as conn:
        assert conn.exec_driver_sql("SELECT native_lang, target_lang, level FROM profiles").all() == [("ar", "en", "B1")]


def test_migrations_build_exactly_the_tables_in_database_tables(tmp_path):
    with migrated(tmp_path / "new.sqlite").connect() as conn:
        assert compare_metadata(MigrationContext.configure(conn), Base.metadata) == []


def test_upgrading_twice_is_a_no_op(tmp_path):
    migrated(tmp_path / "db.sqlite")
    engine = migrated(tmp_path / "db.sqlite")
    with engine.connect() as conn:
        assert conn.exec_driver_sql("SELECT version_num FROM alembic_version").scalar() == "0002"
        assert conn.exec_driver_sql("SELECT COUNT(*) FROM profiles").scalar() == 1
