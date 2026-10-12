from sqlalchemy import ForeignKey
from sqlalchemy.orm import Mapped, mapped_column

from .base import Base


class ChatMessage(Base):
    """One message of the tutor chat, tied to the file and the moment it was asked at."""

    __tablename__ = "chat_messages"

    id: Mapped[int] = mapped_column(primary_key=True)
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id"))
    media_id: Mapped[str] = mapped_column(ForeignKey("media.id"))
    position_ms: Mapped[int]
    role: Mapped[str]  # "user" | "assistant"
    content: Mapped[str]
    created_at: Mapped[int]  # Unix milliseconds
