"""Saved words: saving a card, the vocabulary list, notes, deleting, and exporting."""

import os
import time
from pathlib import Path

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import Invalid, NotFound
from repositories import ProfileRepository, SubtitleRepository, VocabularyRepository, WordStatusRepository
from services.export import obsidian_notes, to_csv


def film_title(media) -> str | None:
    return media and (media.title or Path(media.path).stem)


def entry_view(entry, status: str, media) -> dict:
    """An entry for the app. `file_exists` tells it whether Play clip can work (the sidecar shares its disk)."""
    return {
        **{f: getattr(entry, f) for f in ("id", "term", "lemma", "lang", "kind", "translation", "explanation", "ipa",
                                          "sentence", "notes", "media_id", "source_id", "cue_index", "start_ms",
                                          "end_ms", "due_at", "created_at")},
        "status": status,
        "media_title": film_title(media),
        "media_path": media and media.path,
        "file_exists": bool(media and os.path.exists(media.path)),
        "offset_ms": (media and media.subtitle_offset_ms) or 0,
    }


def owned_entry(s: Session, profile_id: int, entry_id: int):
    entry = VocabularyRepository(s).get(profile_id, entry_id)
    if entry is None:
        raise NotFound(f"No saved word {entry_id}")
    return entry


def entry_by_id(s: Session, profile_id: int, entry_id: int) -> dict:
    """An entry as the app sees it, with its status and film, after any pending changes."""
    s.flush()
    _, rows = VocabularyRepository(s).search(profile_id, entry_id=entry_id)
    return entry_view(*rows[0])


class VocabularyController:
    def __init__(self, sessions: sessionmaker[Session]):
        self.sessions = sessions

    def save(self, source_id: int, cue_index: int, card: dict) -> dict:
        """Copies the card and its line into vocabulary, and marks the word learning. Saving again updates it."""
        with self.sessions.begin() as s:
            profile = ProfileRepository(s).active()
            subtitles = SubtitleRepository(s)
            source, cue = subtitles.get_source(source_id), subtitles.cue(source_id, cue_index)
            if source is None or cue is None:
                raise NotFound(f"No line {cue_index} in subtitle source {source_id}")
            lemma = (card.get("lemma") or card["term"]).lower()
            fields = {"term": card["term"], "kind": card["kind"], "translation": card["translation"],
                      "explanation": card["explanation"], "ipa": card.get("ipa"), "sentence": cue.text,
                      "media_id": source.media_id, "source_id": source_id, "cue_index": cue_index,
                      "start_ms": cue.start_ms, "end_ms": cue.end_ms}
            vocabulary = VocabularyRepository(s)
            entry = vocabulary.find(profile.id, profile.target_lang, lemma)
            if entry is None:
                entry = vocabulary.add(profile_id=profile.id, lang=profile.target_lang, lemma=lemma, **fields)
            else:
                for field, value in fields.items():
                    setattr(entry, field, value)
            WordStatusRepository(s).save(profile.id, profile.target_lang, lemma, "learning")
            return entry_by_id(s, profile.id, entry.id)

    def search(self, **filters) -> dict:
        """{total, entries} of the active learner's saved words. Filters: see VocabularyRepository.search."""
        with self.sessions.begin() as s:
            profile_id = ProfileRepository(s).active().id
            total, rows = VocabularyRepository(s).search(profile_id, **filters)
            return {"total": total, "entries": [entry_view(*row) for row in rows]}

    def films(self) -> list[dict]:
        """For the film filter, one-video export and picking a film to review."""
        with self.sessions.begin() as s:
            profile_id = ProfileRepository(s).active().id
            return [{"media_id": m.id, "title": film_title(m), "count": n, "learning": learning, "due": due}
                    for m, n, learning, due in VocabularyRepository(s).films(profile_id, int(time.time()))]

    def update_notes(self, entry_id: int, notes: str | None) -> dict:
        with self.sessions.begin() as s:
            profile_id = ProfileRepository(s).active().id
            owned_entry(s, profile_id, entry_id).notes = notes or None
            return entry_by_id(s, profile_id, entry_id)

    def delete(self, entry_id: int):
        """The entry goes; the word's known/learning status stays."""
        with self.sessions.begin() as s:
            profile_id = ProfileRepository(s).active().id
            VocabularyRepository(s).delete(owned_entry(s, profile_id, entry_id))

    def export(self, fmt: str, path: str, media_id: str | None = None) -> dict:
        """Writes the whole vocabulary, or one film's words, to `path`: a .csv file, or a folder (created if
        missing) of Obsidian notes. Exporting into the same folder again overwrites notes of the same name."""
        target = Path(path)
        if not target.is_absolute() or not target.parent.is_dir():
            raise Invalid(f"Can't write to {path}: pick a folder that exists")
        entries = self.search(media_id=media_id, sort="az")["entries"]
        if fmt == "csv":
            target.write_text(to_csv(entries), encoding="utf-8-sig")  # the BOM makes Excel read Arabic right
            return {"written": len(entries), "path": str(target)}
        title = "Learnflex vocabulary"
        if media_id:
            title = f"Learnflex - {entries[0]['media_title']}" if entries else f"Learnflex - {media_id[:8]}"
        target.mkdir(exist_ok=True)
        for name, text in obsidian_notes(entries, title).items():
            (target / name).write_text(text, encoding="utf-8")
        return {"written": len(entries), "path": str(target)}
