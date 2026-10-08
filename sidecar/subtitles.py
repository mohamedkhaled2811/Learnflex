"""Subtitle parsing: any text format pysubs2 reads becomes one normalized cue list.

A cue is {"index", "start_ms", "end_ms", "text", "raw_text"}; `index` counts from 0
in start-time order. Speech-recognition cues add "words" later (P2-8).
"""

import html
import re
import shutil
import subprocess
from pathlib import Path

import pysubs2
from charset_normalizer import from_bytes

LEFTOVER_TAG = re.compile(r"<[^>]+>|\{[^}]*\}")
DRAWING = re.compile(r"\\p[1-9]")  # ASS vector drawings, not dialogue
SPACES = re.compile(r"[ \t]+")

# Display keeps these; analysis ignores them (SPEC › Subtitle pipeline).
SOUND = re.compile(r"\[[^\]\n]*\]|\([^)\n]*\)")
SONG = re.compile(r"[♪♫][^\n]*")  # from the first note to the end of the line
SPEAKER = re.compile(r"^[ \t]*-?[ \t]*[A-Z][A-Z0-9 .'-]*:[ \t]*", re.M)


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


def parse(data: bytes, fps: float = 23.976) -> list[dict]:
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


def blank_non_dialogue(text: str) -> str:
    """Sound descriptions, song lines and speaker labels turned into spaces, so offsets still match `text`."""
    for pattern in (SOUND, SONG, SPEAKER):
        text = pattern.sub(lambda m: " " * len(m.group()), text)
    return text


def for_analysis(text: str) -> str:
    """Cue text without sound descriptions, song lines and speaker labels."""
    return _tidy(blank_non_dialogue(text))


def extract(video: Path, index: int, codec: str) -> bytes:
    """One embedded text track through ffmpeg. ASS stays ASS; every other text codec becomes SRT."""
    exe = shutil.which("ffmpeg")
    if exe is None:
        raise RuntimeError("ffmpeg not found")
    fmt = "ass" if codec in ("ass", "ssa") else "srt"
    # ponytail: runs in the request and reads the whole file (seconds on a big MKV); move to a job if it hurts.
    out = subprocess.run(
        [exe, "-v", "error", "-i", str(video), "-map", f"0:{index}", "-c:s", fmt, "-f", fmt, "pipe:1"],
        capture_output=True, timeout=600,
    )
    if out.returncode != 0:
        raise RuntimeError(out.stderr.decode(errors="replace").strip() or "ffmpeg failed")
    return out.stdout
