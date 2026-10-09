"""Subtitles by speech recognition (faster-whisper) for files with no text track in the target language.

Runs on the CPU. The model is downloaded once into `<data-dir>/whisper` the first time a size is used;
after that it loads from disk with no network access. The result is cached as a subtitle source.
"""

import asyncio
import json
import os
import sqlite3
import threading
import time
from pathlib import Path

os.environ.setdefault("HF_HUB_DISABLE_TELEMETRY", "1")

from faster_whisper import WhisperModel  # noqa: E402

from db import session  # noqa: E402

SIZES = ("small", "medium", "large-v3")
MAX_CHARS = 84  # about two subtitle lines
MAX_MS = 7000


def content_hash(media_id: str, size: str, lang: str) -> str:
    return f"whisper:{media_id}:{size}:{lang}"


def source(size: str, lang: str) -> dict:
    """How a transcript appears in the subtitle source list."""
    return {"kind": "whisper", "locator": size, "lang": lang, "codec": "whisper",
            "title": f"Speech recognition ({size})", "image": False}


def stored(conn: sqlite3.Connection, media_id: str) -> list[dict]:
    rows = conn.execute("SELECT locator, lang FROM subtitle_sources WHERE media_id = ? AND kind = 'whisper'", (media_id,))
    return [source(size, lang) for size, lang in rows]


def _fits(words) -> bool:
    return len("".join(w.word for w in words).strip()) <= MAX_CHARS and (words[-1].end - words[0].start) * 1000 <= MAX_MS


def _split(words) -> list[list]:
    """Halve a run of words that is too long for one cue, recursively. The cut goes near the middle
    by characters, and after a comma or full stop when there is one close by."""
    if len(words) == 1 or _fits(words):
        return [words]
    total = sum(len(w.word) for w in words)

    def cost(i):  # cut before words[i]
        left = sum(len(w.word) for w in words[:i])
        return abs(left - total / 2) - (12 if words[i - 1].word.rstrip()[-1:] in ",.;:?!" else 0)

    cut = min(range(1, len(words)), key=cost)
    return _split(words[:cut]) + _split(words[cut:])


def to_cues(segments) -> list[dict]:
    """Recognized segments as cues with word timings. A segment longer than about two lines or
    7 seconds is split between words, into pieces of similar length."""
    cues = []

    def add(start: float, end: float, text: str, words: list):
        if text:
            cues.append({"index": len(cues), "start_ms": round(start * 1000), "end_ms": round(end * 1000),
                         "text": text, "raw_text": text,
                         "words": [{"w": w.word.strip(), "start_ms": round(w.start * 1000), "end_ms": round(w.end * 1000)}
                                   for w in words]})

    for seg in segments:
        if not seg.words:
            add(seg.start, seg.end, seg.text.strip(), [])
            continue
        for part in _split(list(seg.words)):
            add(part[0].start, part[-1].end, "".join(w.word for w in part).strip(), part)
    return cues


def _load(size: str, models: Path, publish) -> WhisperModel:
    try:
        return WhisperModel(size, device="cpu", compute_type="int8", download_root=str(models), local_files_only=True)
    except Exception:  # not downloaded yet
        publish({"type": "progress", "step": "download", "progress": 0})
        return WhisperModel(size, device="cpu", compute_type="int8", download_root=str(models))


async def run(db_path: Path, media_id: str, video: Path, size: str, lang: str, models: Path, publish) -> dict:
    """Transcribe, store the cues as a subtitle source, and return that source's entry."""
    loop = asyncio.get_running_loop()
    stop = threading.Event()  # the thread can't be killed; it checks this between segments

    def work():
        model = _load(size, models, lambda e: loop.call_soon_threadsafe(publish, e))
        segments, info = model.transcribe(str(video), language=lang, word_timestamps=True, vad_filter=True)
        began, out = time.monotonic(), []
        for seg in segments:
            if stop.is_set():
                return None
            out.append(seg)
            done = min(seg.end / info.duration, 1) if info.duration else 0
            left = (time.monotonic() - began) / done * (1 - done) if done else None
            loop.call_soon_threadsafe(publish, {"type": "progress", "step": "recognize", "progress": done,
                                                "seconds_left": round(left) if left is not None else None})
        return out

    publish({"type": "progress", "step": "recognize", "progress": 0, "seconds_left": None})
    try:
        segments = await asyncio.to_thread(work)
    except asyncio.CancelledError:
        stop.set()
        raise
    cues = to_cues(segments)
    with session(db_path) as conn:
        sid = conn.execute(
            "INSERT INTO subtitle_sources (media_id, kind, lang, locator, content_hash) VALUES (?, 'whisper', ?, ?, ?)",
            (media_id, lang, size, content_hash(media_id, size, lang)),
        ).lastrowid
        conn.executemany(
            "INSERT INTO cues (source_id, idx, start_ms, end_ms, text, raw_text, words_json) VALUES (?, ?, ?, ?, ?, ?, ?)",
            [(sid, c["index"], c["start_ms"], c["end_ms"], c["text"], c["raw_text"], json.dumps(c["words"])) for c in cues],
        )
    return source(size, lang)
