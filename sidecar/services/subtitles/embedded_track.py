"""An embedded text track, read whole through the file's own index or a stretch of the film at a time.

ffmpeg has to demux a file from the start to reach a track inside it, which on a large film on a hard disk
takes minutes. Matroska's own cue index names where each subtitle block sits, so a track it serves is read
in one call. Anything else is read in windows, which puts the first lines in front of the learner within
seconds, and the rest there before playback reaches them.
"""

from collections.abc import Iterator
from pathlib import Path
from typing import Callable

from .indexed_track import read_indexed_track
from .subtitle_extractor import extract_track
from .subtitle_parser import parse_subtitles

FIRST_WINDOW_MS = 60 * 1000  # the lines a learner reads first
GROWTH = 2  # each window after the first is twice as long as the one before it,
WINDOW_MS = 5 * 60 * 1000  # up to this: a read that reports how far it has got, often, costs little of it
OVERLAP_MS = 5 * 1000  # a line that starts just before a window's end is read in that window too

Publish = Callable[[list[dict], float, int | None], None]


def windows(duration_ms: int | None) -> Iterator[tuple[int, int | None]]:
    """(start, length) for each stretch to read: short ones first, growing to the cap, and one endless one
    when the film's length is not known."""
    if not duration_ms:
        yield 0, None
        return
    start, length = 0, FIRST_WINDOW_MS
    while start < duration_ms:
        yield start, length
        start += length
        length = min(length * GROWTH, WINDOW_MS)


def read_track(video: Path, index: int, codec: str, duration_ms: int | None, fps: float | None = None,
               publish: Publish = lambda cues, progress, read_through: None) -> list[dict]:
    """Every cue of one embedded track, in order. A track the file's own index reaches comes back in one
    call, which `publish` gets whole; anything else is read a window at a time, `publish` getting the cues
    so far and the share of the film that is behind them after each window."""
    indexed = read_indexed_track(video, index, codec)
    if indexed is not None:
        cues = _cues(indexed, fps)
        publish(list(cues), 1.0, duration_ms)
        return cues
    cues: list[dict] = []
    seen: set[tuple] = set()
    for start, length in windows(duration_ms):
        data = extract_track(video, index, codec, start, None if length is None else length + OVERLAP_MS)
        # The window's lines carry the film's own times, so they go in as they came; only the overlap's
        # second reading of a line is dropped. A stretch with no dialogue in it has no events at all,
        # which is not a broken track.
        if data.strip():
            for cue in _cues(data, fps):
                identity = (cue["start_ms"], cue["end_ms"], cue["text"], cue["raw_text"])
                if identity in seen:
                    continue
                seen.add(identity)
                cues.append({**cue, "index": len(cues)})
        progress = min((start + length) / duration_ms, 1.0) if length and duration_ms else 0.0
        read_through = min(start + length, duration_ms) if length and duration_ms else None
        publish(list(cues), progress, read_through)
    return cues


def _cues(data: bytes, fps: float | None) -> list[dict]:
    """The cues one SRT stretch holds."""
    return parse_subtitles(data, **({"fps": fps} if fps else {}))
