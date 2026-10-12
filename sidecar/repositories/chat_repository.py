import time

from sqlalchemy import select
from sqlalchemy.orm import Session

from database.tables import ChatMessage


class ChatRepository:
    def __init__(self, session: Session):
        self.session = session

    def recent(self, profile_id: int, media_id: str, limit: int) -> list[dict]:
        """The last `limit` messages about this file, oldest first, as {"role", "content"}."""
        rows = self.session.scalars(select(ChatMessage).filter_by(profile_id=profile_id, media_id=media_id)
                                    .order_by(ChatMessage.id.desc()).limit(limit))
        return [{"role": m.role, "content": m.content} for m in reversed(list(rows))]

    def add(self, profile_id: int, media_id: str, position_ms: int, role: str, content: str):
        self.session.add(ChatMessage(profile_id=profile_id, media_id=media_id, position_ms=position_ms, role=role,
                                     content=content, created_at=int(time.time() * 1000)))
