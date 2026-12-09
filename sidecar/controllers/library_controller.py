"""The library: every video under the folders the learner added, how far they are in each, and the video to resume."""

import json
import os
import re
import threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import Invalid
from controllers.profile_controller import ProfileController
from controllers.settings_controller import SettingsController
from repositories import DeckRepository, MediaRepository, VocabularyRepository, WordStatusRepository
from services.media import capture_thumbnail, find_subtitle_tracks, probe, thumbnail_path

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
        # ffprobe's answer per file, with the file's stamp, kept beside the stills: a library
        # is read on every launch, and a file that hasn't changed since only needs its answer
        # read back — from this process's memory or, after a restart, from the file.
        self._probes_path = thumbnails / "probe-cache.json"
        self._probed: dict[str, tuple[tuple[int, int], dict]] = self._load_probes()
        # Stamps whose probe or still already failed in this process: asked again on the next
        # launch, not again on every read of this one.
        self._failed: set[tuple[str, tuple[int, int]]] = set()
        self._still_failed: set[tuple[str, tuple[int, int]]] = set()
        self._probing_lock = threading.Lock()
        self._probing_active = False

    def library(self) -> dict:
        """Every video under the added folders, the folders themselves, and the video to resume.

        The folders are rescanned on every call, so files added while the app was closed are here.
        A file measured since — its duration, its tracks, its still — is read back; one not
        yet measured is answered without them and measured afterwards, `probing` true until
        the measurements land and a later call carries them."""
        roots = [Path(path) for path in self.settings.load()["media_folders"]]
        found: dict[str, Path] = {}
        folders = []
        for root in roots:
            files = videos_in(root)
            folders.append({"path": str(root), "name": root.name or str(root), "count": len(files)})
            # One root inside another would otherwise list the same file twice.
            found.update({str(file): file for file in files})
        files = list(found.values())

        probes: list[dict | None] = []
        stills: list[Path | None] = []
        listings: dict[Path, list[Path]] = {}
        unmeasured = []
        for file in files:
            stamp = self._stamp(file)
            answered = self._probed.get(str(file))
            answered = answered[1] if answered is not None and stamp is not None and answered[0] == stamp else None
            still = self._still_path(file)
            probes.append(answered)
            stills.append(still)
            missing_probe = answered is None and stamp is not None and (str(file), stamp) not in self._failed
            missing_still = still is None and stamp is not None and (str(file), stamp) not in self._still_failed
            if missing_probe or missing_still:
                unmeasured.append(file)

        # Measuring a file opens it: on a disk of spinning platters that is the read the
        # library waits on, so it happens afterwards, off the answer's clock. The answer
        # says probing while the measurements are still coming; the next read carries them.
        if unmeasured:
            self._probe_in_background(unmeasured)
        probing = bool(unmeasured) or self._probing_active

        profile_id, learner = self.profiles.active_learner()
        with self.sessions.begin() as s:
            rows = MediaRepository(s).by_paths([str(f) for f in files])
            known = WordStatusRepository(s).known_lemmas(profile_id, learner.target_lang)
            saved = {m.id: n for m, n, *_ in VocabularyRepository(s).films(profile_id)}
            decks = DeckRepository(s)
            videos = []
            for file, answered, still in zip(files, probes, stills):
                if file.parent not in listings:
                    try:
                        listings[file.parent] = list(file.parent.iterdir())
                    except OSError:
                        listings[file.parent] = []
                videos.append(self._video(decks, file, answered, rows.get(str(file)), profile_id,
                                          known, saved, still, listings[file.parent]))
            opened = [rows[v["path"]] for v in videos if v["status"] == "progress"]
            last = max(opened, key=lambda m: m.opened_at or 0, default=None)
            resume = None if last is None else {
                "path": last.path, "upcoming": self._upcoming(decks, last, profile_id, learner.target_lang)}

        return {"folders": folders, "videos": videos, "resume": resume, "probing": probing}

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

    @staticmethod
    def _stamp(file: Path) -> tuple[int, int] | None:
        """The file's stamp — modification time and size — or None when it cannot be read."""
        try:
            stamp = file.stat()
        except OSError:  # gone between the scan and the read
            return None
        return (stamp.st_mtime_ns, stamp.st_size)

    def _probe(self, file: Path) -> dict:
        key = self._stamp(file)
        if key is None:
            return {"error": "file not found"}
        cached = self._probed.get(str(file))
        if cached is not None and cached[0] == key:
            return cached[1]
        answer = probe(file)
        # probe() always carries an "error" key — None when it read the file, its stderr
        # when the container is damaged but readable — so an answer is kept unless it never
        # got far enough to measure anything: no duration was read.
        if "duration_s" in answer:
            self._probed[str(file)] = (key, answer)
        return answer

    def _still_path(self, file: Path) -> Path | None:
        """The file's still if one is already taken and fresh; taking one is left to the
        background measurement, which pays ffmpeg's seek per file off the answer's clock."""
        still = thumbnail_path(file, self.thumbnails)
        try:
            if still.exists() and still.stat().st_mtime >= file.stat().st_mtime:
                return still
        except OSError:
            pass
        return None

    def _still(self, pair: tuple[Path, dict]) -> Path | None:
        file, probed = pair
        return capture_thumbnail(file, self.thumbnails, probed.get("duration_s"))

    def _probe_in_background(self, files: list[Path]) -> None:
        """Starts measuring `files` on its own thread, unless a batch is already running;
        files it does not cover are picked up by the next read that still misses them."""
        with self._probing_lock:
            if self._probing_active:
                return
            self._probing_active = True
        threading.Thread(target=self._probe_batch, args=(files,), daemon=True).start()

    def _probe_batch(self, files: list[Path]) -> None:
        """Probes then takes the stills of `files`, remembers which of them could not be
        measured, and keeps every answer for the next launch."""
        try:
            with ThreadPoolExecutor(4) as pool:
                answers = list(pool.map(self._probe, files))
            for file, answer in zip(files, answers):
                stamp = self._stamp(file)
                if stamp is not None and (not isinstance(answer, dict) or "duration_s" not in answer):
                    self._failed.add((str(file), stamp))
            # Kept now, before the stills: closing the app during them must not lose the
            # measurements already taken, which a cold disk may have paid minutes for.
            self._save_probes()
            with ThreadPoolExecutor(2) as pool:
                pairs = [(file, self._probed.get(str(file), (None, {}))[1]) for file in files]
                stills = list(pool.map(self._still, pairs))
            for file, still in zip(files, stills):
                stamp = self._stamp(file)
                if still is None and stamp is not None:
                    self._still_failed.add((str(file), stamp))
            self._save_probes()
        finally:
            with self._probing_lock:
                self._probing_active = False

    def _load_probes(self) -> dict[str, tuple[tuple[int, int], dict]]:
        """The probe answers kept from earlier launches; a file that cannot be read as
        answers answers empty, and every file is measured again."""
        try:
            saved = json.loads(self._probes_path.read_text(encoding="utf-8"))
            return {
                path: ((int(mtime_ns), int(size)), answer)
                for path, (mtime_ns, size, answer) in saved.items()
            }
        except (OSError, ValueError, TypeError, AttributeError):
            return {}

    def _save_probes(self) -> None:
        """Every probe answer held, written beside itself and moved over the old file,
        so a read never meets a half-written cache."""
        try:
            self.thumbnails.mkdir(parents=True, exist_ok=True)
            tmp = self._probes_path.with_name(self._probes_path.stem + ".tmp.json")
            tmp.write_text(
                json.dumps({path: [key[0], key[1], answer] for path, (key, answer) in self._probed.items()}),
                encoding="utf-8",
            )
            tmp.replace(self._probes_path)
        except OSError:
            pass

    @staticmethod
    def _video(decks: DeckRepository, file: Path, probed: dict | None, media, profile_id: int,
               known: set[str], saved: dict[str, int], thumbnail: Path | None,
               siblings: list[Path]) -> dict:
        probed = probed or {}
        tracks = [t for t in find_subtitle_tracks(file, probed.get("streams", []), siblings) if not t["image"]]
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
