import time

from sqlalchemy import select
from sqlalchemy.orm import Session

from database.tables import Media

# A whole library is more paths than one statement takes parameters.
_PATHS_PER_QUERY = 500


class MediaRepository:
    def __init__(self, session: Session):
        self.session = session

    def get(self, media_id: str) -> Media | None:
        return self.session.get(Media, media_id)

    def save_opened(self, media_id: str, path: str, title: str) -> Media:
        """The row for an opened file. Known content under a new name keeps its row and gets the new path."""
        media = self.get(media_id)
        now = int(time.time() * 1000)
        if media is None:
            media = Media(id=media_id, path=path, title=title, created_at=now)
            self.session.add(media)
        else:
            media.path = path
        media.opened_at = now
        self.session.flush()
        return media

    def by_paths(self, paths: list[str]) -> dict[str, Media]:
        """The rows last opened from these paths, by path. A file never opened has none."""
        found = {}
        for start in range(0, len(paths), _PATHS_PER_QUERY):
            chunk = paths[start:start + _PATHS_PER_QUERY]
            found.update({m.path: m for m in self.session.scalars(select(Media).where(Media.path.in_(chunk)))})
        return found
