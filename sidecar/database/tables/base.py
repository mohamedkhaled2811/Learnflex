from sqlalchemy.orm import DeclarativeBase


class Base(DeclarativeBase):
    """Parent of every table class. `Base.metadata` is what Alembic compares against."""
