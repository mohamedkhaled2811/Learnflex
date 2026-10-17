import time

from sqlalchemy import and_, case, delete, func, or_, select
from sqlalchemy.orm import Session

from database.tables import Media, ReviewLog, VocabularyEntry, WordStatus

V = VocabularyEntry
STATUS = func.coalesce(WordStatus.status, "unknown")
SORTS = {
    "newest": (V.created_at.desc(), V.id.desc()),
    "oldest": (V.created_at, V.id),
    "az": (func.lower(V.term),),
    "due": (V.due_at.asc().nulls_first(), V.id),  # never reviewed counts as due now
    # one film's words together, in the film's order; the film with the most overdue word first
    "review": (func.min(func.coalesce(V.due_at, 0)).over(partition_by=V.media_id), V.media_id, V.start_ms, V.id),
    "timeline": (V.start_ms, V.id),
}


class VocabularyRepository:
    def __init__(self, session: Session):
        self.session = session

    def get(self, profile_id: int, entry_id: int) -> VocabularyEntry | None:
        entry = self.session.get(V, entry_id)
        return entry if entry and entry.profile_id == profile_id else None

    def find(self, profile_id: int, lang: str, lemma: str) -> VocabularyEntry | None:
        return self.session.scalar(select(V).filter_by(profile_id=profile_id, lang=lang, lemma=lemma))

    def add(self, **fields) -> VocabularyEntry:
        entry = V(created_at=int(time.time()), **fields)
        self.session.add(entry)
        self.session.flush()
        return entry

    def delete(self, entry: VocabularyEntry):
        self.session.execute(delete(ReviewLog).filter_by(vocabulary_id=entry.id))
        self.session.delete(entry)

    def search(self, profile_id: int, *, q: str = "", status: str | None = None, kind: str | None = None,
               media_id: str | None = None, since: int | None = None, due_by: int | None = None,
               entry_id: int | None = None, sort: str = "newest", limit: int | None = None, offset: int = 0
               ) -> tuple[int, list[tuple[VocabularyEntry, str, Media | None]]]:
        """(total matching, one page of (entry, word status, media)), in one query each."""
        query = (select(V, STATUS, Media)
                 .outerjoin(WordStatus, and_(WordStatus.profile_id == V.profile_id, WordStatus.lang == V.lang,
                                             WordStatus.lemma == V.lemma))
                 .outerjoin(Media, Media.id == V.media_id)
                 .where(V.profile_id == profile_id))
        if entry_id is not None:
            query = query.where(V.id == entry_id)
        if q:
            query = query.where(or_(*(col.icontains(q, autoescape=True) for col in (V.term, V.translation, V.notes))))
        if status:
            query = query.where(STATUS == status)
        if kind:
            query = query.where(V.kind == kind)
        if media_id:
            query = query.where(V.media_id == media_id)
        if since is not None:
            query = query.where(V.created_at >= since)
        if due_by is not None:
            query = query.where(or_(V.due_at.is_(None), V.due_at <= due_by))
        total = self.session.scalar(select(func.count()).select_from(query.subquery()))
        rows = self.session.execute(query.order_by(*SORTS[sort]).limit(limit).offset(offset)).all()
        return total, [tuple(r) for r in rows]

    def films(self, profile_id: int) -> list[tuple[Media, int, int, int]]:
        """Each film the learner saved words from, by title: (film, saved, still learning, due now)."""
        due_by = int(time.time())
        learning = func.count(case((STATUS == "learning", 1)))
        due = func.count(case((or_(V.due_at.is_(None), V.due_at <= due_by), 1)))
        rows = self.session.execute(
            select(Media, func.count(V.id), learning, due).join(V, V.media_id == Media.id)
            .outerjoin(WordStatus, and_(WordStatus.profile_id == V.profile_id, WordStatus.lang == V.lang,
                                        WordStatus.lemma == V.lemma))
            .where(V.profile_id == profile_id).group_by(Media.id).order_by(func.lower(Media.title)))
        return [tuple(r) for r in rows]

    def log_review(self, entry_id: int, rating: str):
        self.session.add(ReviewLog(vocabulary_id=entry_id, rating=rating, reviewed_at=int(time.time())))
