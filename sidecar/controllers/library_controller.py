"""The library: every video under the folders the learner added, how far they are in each, and the video to resume."""

import os
import re
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import Invalid
from controllers.profile_controller import ProfileController
from controllers.settings_controller import SettingsController
from repositories import DeckRepository, MediaRepository, VocabularyRepository, WordStatusRepository
from services.media import capture_thumbnail, find_subtitle_tracks, probe

VIDEO_EXTS = {".mkv", ".mp4", ".m4v", ".mov", ".avi", ".webm", ".ts", ".m2ts", ".mts", ".flv", ".wmv", ".asf",
              ".mpg", ".mpeg", ".vob", ".ogv", ".3gp"}
EPISODE = re.compile(r"[Ss]\d{1,2}[ ._-]?[Ee](\d{1,3})")
UPCOMING_MS = 6 * 60 * 1000  # "Coming up when you resume" looks this far ahead


def natural_key(name: str) -> list:
    """Episode 2 before Episode 10."""
    return [int(part) if part.isdigit() else part.lower() for part in re.split(r"(\d+)", name)]


def videos_in(folder: Path) -> list[Path]:
    """Every video under `folder`, its subfolders included, skipping hidden names.

    Ordered by relative path with numbers read as numbers, so a show's seasons and episodes come out in the
    order they are watched. A folder that can't be read answers empty instead of raising.
    """
    found = []
    for root, dirs, files in os.walk(folder):
        dirs[:] = [d for d in dirs if not d.startswith(".")]
        found.extend(Path(root) / name for name in files
                     if not name.startswith(".") and Path(name).suffix.lower() in VIDEO_EXTS)
    return sorted(found, key=lambda f: natural_key(_relative(f, folder)))


def _relative(file: Path, folder: Path) -> str:
    try:
        return str(file.relative_to(folder))
    except ValueError:  # a link to somewhere else: sorted by its own path
        return str(file)


class LibraryController:
    def __init__(self, sessions: sessionmaker[Session], settings: SettingsController,
                 profiles: ProfileController, thumbnails: Path):
        self.sessions = sessions
        self.settings = settings
        self.profiles = profiles
        # The folder our own stills live in, inside the app's data directory.
        self.thumbnails = thumbnails
        # ffprobe's answer per file, with the file's stamp: a library is read on every launch, and a file that
        # hasn't changed since only needs its answer read back.
        self._probed: dict[str, tuple[tuple[int, int], dict]] = {}

    def library(self) -> dict:
        """Every video under the added folders, the folders themselves, and the video to resume.

        The folders are rescanned on every call, so files added while the app was closed are here."""
        roots = [Path(path) for path in self.settings.load()["media_folders"]]
        found: dict[str, Path] = {}
        folders = []
        for root in roots:
            files = videos_in(root)
            folders.append({"path": str(root), "name": root.name or str(root), "count": len(files)})
            # One root inside another would otherwise list the same file twice.
            found.update({str(file): file for file in files})
        files = list(found.values())

        probes = self._probe_all(files)
        stills = self._stills(files, probes)
        profile_id, learner = self.profiles.active_learner()
        with self.sessions.begin() as s:
            rows = MediaRepository(s).by_paths([str(f) for f in files])
            known = WordStatusRepository(s).known_lemmas(profile_id, learner.target_lang)
            saved = {m.id: n for m, n, *_ in VocabularyRepository(s).films(profile_id)}
            decks = DeckRepository(s)
            videos = [self._video(decks, f, p, rows.get(str(f)), profile_id, known, saved, still)
                      for f, p, still in zip(files, probes, stills)]
            opened = [rows[v["path"]] for v in videos if v["status"] == "progress"]
            last = max(opened, key=lambda m: m.opened_at or 0, default=None)
            resume = None if last is None else {
                "path": last.path, "upcoming": self._upcoming(decks, last, profile_id, learner.target_lang)}

        return {"folders": folders, "videos": videos, "resume": resume}

    def add_folder(self, path: str) -> dict:
        """Adds `path` to the folders the library reads, and answers the library it makes."""
        folder = Path(path).expanduser()
        if not folder.is_dir():
            raise Invalid(f"Not a folder: {path}")
        added = self.settings.load()["media_folders"]
        if str(folder) not in added:
            self.settings.update({"media_folders": [*added, str(folder)]})
        return self.library()

    def remove_folder(self, path: str) -> dict:
        """Stops reading `path`. The files are left where they are, and so is the learner's progress in them."""
        target = str(Path(path).expanduser())
        added = self.settings.load()["media_folders"]
        self.settings.update({"media_folders": [p for p in added if p != target]})
        return self.library()

    def _probe_all(self, files: list[Path]) -> list[dict]:
        with ThreadPoolExecutor(8) as pool:
            return list(pool.map(self._probe, files))

    def _probe(self, file: Path) -> dict:
        try:
            stamp = file.stat()
            key = (stamp.st_mtime_ns, stamp.st_size)
        except OSError:  # gone between the scan and the read
            return {"error": "file not found"}
        cached = self._probed.get(str(file))
        if cached is not None and cached[0] == key:
            return cached[1]
        answer = probe(file)
        if "error" not in answer:  # a timeout or a missing ffprobe is asked again on the next read
            self._probed[str(file)] = (key, answer)
        return answer

    def _stills(self, files: list[Path], probes: list[dict]) -> list[Path | None]:
        """Each file's still, taken beside the probes: the first read pays
        ffmpeg's seek per file, later reads only stat the cache."""
        with ThreadPoolExecutor(8) as pool:
            return list(pool.map(self._still, zip(files, probes)))

    def _still(self, pair: tuple[Path, dict]) -> Path | None:
        file, probed = pair
        return capture_thumbnail(file, self.thumbnails, probed.get("duration_s"))

    @staticmethod
    def _video(decks: DeckRepository, file: Path, probed: dict, media, profile_id: int, known: set[str],
               saved: dict[str, int], thumbnail: Path | None) -> dict:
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
            "thumbnail": str(thumbnail) if thumbnail else None,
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
