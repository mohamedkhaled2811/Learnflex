"""Media identity: one id per file content, so renames and moves keep their data."""

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

CHUNK = 4 * 1024 * 1024

# Subtitle codecs ffmpeg can turn into text. Anything else (PGS, VobSub, DVB) is a picture.
TEXT_SUBS = {"subrip", "ass", "ssa", "webvtt", "mov_text", "microdvd", "text", "subviewer", "realtext", "sami"}
SUB_EXTS = {".srt", ".vtt", ".ass", ".ssa", ".sub"}


def media_id(path: Path) -> str:
    """SHA-256 of the size (decimal) plus the first and last 4 MB."""
    size = path.stat().st_size
    h = hashlib.sha256(str(size).encode())
    with path.open("rb") as f:
        h.update(f.read(CHUNK))
        f.seek(max(size - CHUNK, 0))
        h.update(f.read(CHUNK))
    return h.hexdigest()


def probe(path: Path) -> dict:
    """Container and stream summary from ffprobe, or its error text. Never raises."""
    # ponytail: ffprobe from PATH in dev; packaging bundles it next to the sidecar.
    exe = shutil.which("ffprobe")
    if exe is None:
        return {"error": "ffprobe not found"}
    try:
        out = subprocess.run(
            [exe, "-v", "error", "-show_format", "-show_streams", "-of", "json", str(path)],
            capture_output=True, text=True, timeout=30,
        )
    except subprocess.TimeoutExpired:
        return {"error": "ffprobe timed out"}
    data = json.loads(out.stdout or "{}")
    fmt = data.get("format", {})
    streams = [
        {
            "index": s.get("index"),
            "type": s.get("codec_type"),
            "codec": s.get("codec_name"),
            "profile": s.get("profile"),
            "width": s.get("width"),
            "height": s.get("height"),
            "pix_fmt": s.get("pix_fmt"),
            "channels": s.get("channels"),
            "language": s.get("tags", {}).get("language"),
            "title": s.get("tags", {}).get("title"),
            "fps": _rate(s.get("avg_frame_rate")),
            "rotate": _rotation(s),
        }
        for s in data.get("streams", [])
    ]
    return {
        "container": fmt.get("format_long_name"),
        "duration_s": float(fmt["duration"]) if "duration" in fmt else None,
        "streams": streams,
        # ffprobe can read the streams and still report the file as damaged.
        "error": out.stderr.strip() or None,
    }


def _rotation(stream: dict) -> int:
    """Clockwise degrees to turn the picture for display, as mpv's `video-params/rotate`.
    ffprobe 4 has a `rotate` tag (clockwise); newer ones only the display matrix (counter-clockwise)."""
    if "rotate" in stream.get("tags", {}):
        return int(stream["tags"]["rotate"]) % 360
    for side in stream.get("side_data_list", []):
        if "rotation" in side:
            return int(-side["rotation"]) % 360
    return 0


def _rate(text: str | None) -> float | None:
    """ffprobe's '24000/1001' as a number; None for '0/0' or missing."""
    try:
        num, den = (text or "").split("/")
        return float(num) / float(den) if float(den) else None
    except ValueError:
        return None


def subtitle_sources(video: Path, streams: list[dict]) -> list[dict]:
    """External files next to the video (Movie.srt, Movie.en.srt), then embedded subtitle streams."""
    found = []
    for f in sorted(video.parent.iterdir()):
        if f.suffix.lower() not in SUB_EXTS or not f.name.startswith(video.stem + "."):
            continue
        middle = f.name[len(video.stem) + 1 : -len(f.suffix)]  # "", "en", "en.forced"
        found.append({
            "kind": "external",
            "locator": str(f),
            "lang": middle.split(".")[0] or None,
            "codec": f.suffix[1:].lower(),
            "title": f.name,
            # A .sub next to a .idx is VobSub (pictures), not MicroDVD text.
            "image": f.suffix.lower() == ".sub" and f.with_suffix(".idx").exists(),
        })
    for s in streams:
        if s["type"] == "subtitle":
            found.append({
                "kind": "embedded",
                "locator": str(s["index"]),
                "lang": s["language"],
                "codec": s["codec"],
                "title": s["title"],
                "image": s["codec"] not in TEXT_SUBS,
            })
    return found
