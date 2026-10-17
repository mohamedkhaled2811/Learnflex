"""The library: the videos in a folder, how far the learner is in each, and the folders around it."""

import re
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import NotFound
from controllers.profile_controller import ProfileController
from controllers.settings_controller import SettingsController
from repositories import DeckRepository, MediaRepository, VocabularyRepository, WordStatusRepository
from services.media import find_subtitle_tracks, probe

VIDEO_EXTS = {".mkv", ".mp4", ".m4v", ".mov", ".avi", ".webm", ".ts", ".m2ts", ".mts", ".flv", ".wmv", ".asf",
              ".mpg", ".mpeg", ".vob", ".ogv", ".3gp"}
EPISODE = re.compile(r"[Ss]\d{1,2}[ ._-]?[Ee](\d{1,3})")
UPCOMING_MS = 6 * 60 * 1000  # "Coming up when you resume" looks this far ahead


def natural_key(name: str) -> list:
    """Episode 2 before Episode 10."""
    return [int(part) if part.isdigit() else part.lower() for part in re.split(r"(\d+)", name)]


def videos_in(folder: Path) -> list[Path]:
    try:
        return sorted((f for f in folder.iterdir() if f.suffix.lower() in VIDEO_EXTS and f.is_file()),
                      key=lambda f: natural_key(f.name))
    except OSError:  # unreadable folder: shown as empty
        return []


def folders_in(folder: Path) -> list[dict]:
    """The folders inside `folder` that hold videos, with how many."""
    try:
        dirs = sorted((d for d in folder.iterdir() if d.is_dir() and not d.name.startswith(".")),
                      key=lambda d: natural_key(d.name))
    except OSError:
        return []
    return [{"path": str(d), "name": d.name, "count": n} for d in dirs if (n := len(videos_in(d)))]


class LibraryController:
    def __init__(self, sessions: sessionmaker[Session], settings: SettingsController, profiles: ProfileController):
        self.sessions = sessions
        self.settings = settings
        self.profiles = profiles

    def folder(self, path: str | None) -> dict:
        """The folder at `path`, or the one shown last; showing one remembers it. {"path": None} when no folder
        was ever shown or the last one is gone."""
        if path is None:
            path = self.settings.load()["last_folder"]
            if path is None or not Path(path).is_dir():
                return {"path": None}
        folder = Path(path)
        if not folder.is_dir():
            raise NotFound(f"No such folder: {path}")
        self.settings.update({"last_folder": str(folder)})

        files = videos_in(folder)
        # ponytail: one ffprobe per file on every visit; cache by path and mtime if big folders feel slow.
        with ThreadPoolExecutor(8) as pool:
            probes = list(pool.map(probe, files))
        profile_id, learner = self.profiles.active_learner()
        with self.sessions.begin() as s:
            rows = MediaRepository(s).by_paths([str(f) for f in files])
            known = WordStatusRepository(s).known_lemmas(profile_id, learner.target_lang)
            saved = {m.id: n for m, n, *_ in VocabularyRepository(s).films(profile_id)}
            decks = DeckRepository(s)
            videos = [self._video(decks, f, p, rows.get(str(f)), profile_id, known, saved)
                      for f, p in zip(files, probes)]
            opened = [rows[v["path"]] for v in videos if v["status"] == "progress"]
            last = max(opened, key=lambda m: m.opened_at or 0, default=None)
            resume = None if last is None else {
                "path": last.path, "upcoming": self._upcoming(decks, last, profile_id, learner.target_lang)}

        parent = folder.parent if folder.parent != folder else None
        return {
            "path": str(folder),
            "name": folder.name or str(folder),
            "parent": None if parent is None else {"path": str(parent), "name": parent.name or str(parent)},
            # The folder and its neighbours, to switch season; then the folders inside it.
            "siblings": folders_in(parent) if parent else [],
            "children": folders_in(folder),
            "videos": videos,
            "resume": resume,
        }

    @staticmethod
    def _video(decks: DeckRepository, file: Path, probed: dict, media, profile_id: int, known: set[str],
               saved: dict[str, int]) -> dict:
        tracks = [t for t in find_subtitle_tracks(file, probed.get("streams", [])) if not t["image"]]
        position = (media.last_position_ms or 0) if media else 0
        episode = EPISODE.search(file.stem)
        video = {
            "path": str(file),
            "file": file.name,
            "title": file.stem,
            "episode": int(episode.group(1)) if episode else None,
            "duration_ms": round(probed["duration_s"] * 1000) if probed.get("duration_s") else None,
            "position_ms": position,
            "status": "progress" if position > 0 else "watched" if media and media.watched else "new",
            "subtitles": list(dict.fromkeys(t["lang"].upper() for t in tracks if t["lang"])),
            "has_subtitles": bool(tracks),
            "known_pct": None,
            "new_words": None,
            "saved_words": saved.get(media.id, 0) if media else 0,
        }
        deck = decks.latest_for_media(profile_id, media.id) if media else None
        if deck and deck.content_word_count:
            unknown = {lemma: n for lemma, n in decks.rare_lemma_counts(deck.id).items() if lemma not in known}
            video["known_pct"] = round(100 * (1 - sum(unknown.values()) / deck.content_word_count))
            video["new_words"] = len(unknown)
        return video

    @staticmethod
    def _upcoming(decks: DeckRepository, media, profile_id: int, lang: str) -> dict:
        """Translated cards not known yet, heard within the next few minutes after the saved position."""
        deck = decks.latest_for_media(profile_id, media.id)
        cards = decks.cards(deck, lang) if deck else []
        offset = media.subtitle_offset_ms or 0
        at = (media.last_position_ms or 0) - offset
        soon = sorted(
            ((min(o["start_ms"] for o in hits), c)
             for c in cards if c["translated"] and c["status"] != "known"
             if (hits := [o for o in c["occurrences"] if at < o["start_ms"] <= at + UPCOMING_MS])),
            key=lambda pair: pair[0])
        return {
            "minutes": UPCOMING_MS // 60000,
            "count": len(soon),
            "words": [{"term": c["term"], "translation": c["translation"], "type": c["type"], "at_ms": start + offset}
                      for start, c in soon[:3]],
        }
