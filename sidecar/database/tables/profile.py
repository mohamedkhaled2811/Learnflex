from sqlalchemy.orm import Mapped, mapped_column

from .base import Base


class Profile(Base):
    """A learner: the language they speak, the one they learn, and their CEFR level."""

    __tablename__ = "profiles"

    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str]
    native_lang: Mapped[str]  # BCP-47, e.g. "ar"
    target_lang: Mapped[str]  # e.g. "en"
    level: Mapped[str]  # "A1" … "C2"
    created_at: Mapped[int]  # Unix seconds
