from sqlalchemy.orm import Mapped, mapped_column

from .base import Base


class Setting(Base):
    """One saved setting. Unsaved settings use the defaults in controllers.settings_controller."""

    __tablename__ = "settings"

    key: Mapped[str] = mapped_column(primary_key=True)
    value: Mapped[str]  # JSON text
