import json

from sqlalchemy import select
from sqlalchemy.orm import Session

from database.tables import Cue, SubtitleSource


class SubtitleRepository:
    def __init__(self, session: Session):
        self.session = session

    def get_source(self, source_id: int) -> SubtitleSource | None:
        return self.session.get(SubtitleSource, source_id)

    def find_source(self, media_id: str, kind: str, locator: str, content_hash: str) -> SubtitleSource | None:
        return self.session.scalar(select(SubtitleSource).filter_by(
            media_id=media_id, kind=kind, locator=locator, content_hash=content_hash))

    def has_content_hash(self, content_hash: str) -> bool:
        return self.session.scalar(select(SubtitleSource.id).filter_by(content_hash=content_hash).limit(1)) is not None

    def whisper_sources(self, media_id: str) -> list[SubtitleSource]:
        return list(self.session.scalars(select(SubtitleSource).filter_by(media_id=media_id, kind="whisper")))

    def add_source(self, media_id: str, kind: str, lang: str | None, locator: str, content_hash: str,
                   cues: list[dict]) -> SubtitleSource:
        """A new source with its cues. Cue dicts are the parser's, optionally with `words`."""
        source = SubtitleSource(media_id=media_id, kind=kind, lang=lang, locator=locator, content_hash=content_hash)
        self.session.add(source)
        self.session.flush()
        self.session.add_all(
            Cue(source_id=source.id, idx=c["index"], start_ms=c["start_ms"], end_ms=c["end_ms"], text=c["text"],
                raw_text=c["raw_text"], words_json=json.dumps(c["words"]) if "words" in c else None)
            for c in cues
        )
        return source

    def cue(self, source_id: int, cue_index: int) -> Cue | None:
        return self.session.get(Cue, (source_id, cue_index))

    def cues(self, source_id: int, until_ms: int | None = None) -> list[dict]:
        """The source's cues in order, as the parser makes them; only those starting by `until_ms` if given."""
        query = select(Cue).filter_by(source_id=source_id).order_by(Cue.idx)
        if until_ms is not None:
            query = query.where(Cue.start_ms <= until_ms)
        return [
            {"index": c.idx, "start_ms": c.start_ms, "end_ms": c.end_ms, "text": c.text, "raw_text": c.raw_text,
             **({"words": json.loads(c.words_json)} if c.words_json else {})}
            for c in self.session.scalars(query)
        ]
