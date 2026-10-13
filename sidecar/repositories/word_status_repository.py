import time

from sqlalchemy import select
from sqlalchemy.orm import Session

from database.tables import WordStatus


class WordStatusRepository:
    def __init__(self, session: Session):
        self.session = session

    def save(self, profile_id: int, lang: str, lemma: str, status: str):
        self.session.merge(WordStatus(profile_id=profile_id, lang=lang, lemma=lemma, status=status,
                                      updated_at=int(time.time())))

    def known_lemmas(self, profile_id: int, lang: str) -> set[str]:
        return set(self.session.scalars(
            select(WordStatus.lemma).filter_by(profile_id=profile_id, lang=lang, status="known")))

    def lemmas_with_status(self, profile_id: int, lang: str) -> set[str]:
        return set(self.session.scalars(select(WordStatus.lemma).filter_by(profile_id=profile_id, lang=lang)))
