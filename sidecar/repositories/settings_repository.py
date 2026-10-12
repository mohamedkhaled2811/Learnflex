import json
from typing import Any

from sqlalchemy import select
from sqlalchemy.orm import Session

from database.tables import Setting


class SettingsRepository:
    """Saved settings as a key → value store. Values are stored as JSON text."""

    def __init__(self, session: Session):
        self.session = session

    def all(self) -> dict[str, Any]:
        return {s.key: json.loads(s.value) for s in self.session.scalars(select(Setting))}

    def get(self, key: str, default: Any = None) -> Any:
        row = self.session.get(Setting, key)
        return json.loads(row.value) if row else default

    def put(self, changes: dict[str, Any]):
        for key, value in changes.items():
            self.session.merge(Setting(key=key, value=json.dumps(value)))
