from sqlalchemy import select
from sqlalchemy.orm import Session

from database.tables import Profile


class ProfileRepository:
    def __init__(self, session: Session):
        self.session = session

    def active(self) -> Profile:
        """The learner using the app.
        ponytail: the first profile until a profile picker exists (PLAN P3-1); migration 0001 seeds one."""
        return self.session.scalars(select(Profile).order_by(Profile.id)).first()
