import time

from sqlalchemy import select
from sqlalchemy.orm import Session

from database.tables import Profile
from repositories.settings_repository import SettingsRepository

ACTIVE_KEY = "active_profile_id"


class ProfileRepository:
    def __init__(self, session: Session):
        self.session = session

    def all(self) -> list[Profile]:
        return list(self.session.scalars(select(Profile).order_by(Profile.id)))

    def get(self, profile_id: int) -> Profile | None:
        return self.session.get(Profile, profile_id)

    def add(self, **fields) -> Profile:
        profile = Profile(created_at=int(time.time()), **fields)
        self.session.add(profile)
        self.session.flush()
        return profile

    def active(self) -> Profile:
        """The learner using the app: the one last picked, or the first one (migration 0001 seeds it)."""
        chosen = SettingsRepository(self.session).get(ACTIVE_KEY)
        profile = self.get(chosen) if chosen is not None else None
        return profile or self.session.scalars(select(Profile).order_by(Profile.id)).first()

    def activate(self, profile_id: int):
        SettingsRepository(self.session).put({ACTIVE_KEY: profile_id})
