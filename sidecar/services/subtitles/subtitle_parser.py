"""Turns any text subtitle format pysubs2 reads into one list of cues.

A cue is {"index", "start_ms", "end_ms", "text", "raw_text"}; `index` counts from 0 in start-time order.
"""

import html
import re

import pysubs2
from charset_normalizer import from_bytes

LEFTOVER_TAG = re.compile(r"<[^>]+>|\{[^}]*\}")
DRAWING = re.compile(r"\\p[1-9]")  # ASS vector drawings, not dialogue
SPACES = re.compile(r"[ \t]+")


def decode(data: bytes) -> str:
    """UTF-8 (with or without BOM) when it decodes cleanly, otherwise charset-normalizer's guess."""
    try:
        return data.decode("utf-8-sig")
    except UnicodeDecodeError:
        best = from_bytes(data).best()
        if best is None:
            raise ValueError("Can't tell this subtitle file's encoding") from None
        return str(best)


def _tidy(text: str) -> str:
    lines = (SPACES.sub(" ", line).strip() for line in text.splitlines())
    return "\n".join(line for line in lines if line)


def parse_subtitles(data: bytes, fps: float = 23.976) -> list[dict]:
    """Parse SRT, WebVTT, ASS/SSA, MicroDVD and the rest. `fps` only matters for frame-based formats."""
    subs = pysubs2.SSAFile.from_string(decode(data), fps=fps)
    events = sorted(
        (e for e in subs if not e.is_comment and not DRAWING.search(e.text)),
        key=lambda e: (e.start, e.end),
    )
    cues = []
    for e in events:
        # plaintext drops ASS override tags and turns \N into newlines; the rest is HTML leftovers.
        text = _tidy(html.unescape(LEFTOVER_TAG.sub("", e.plaintext)))
        if text:
            cues.append({"index": len(cues), "start_ms": e.start, "end_ms": e.end, "text": text, "raw_text": e.text})
    return cues
