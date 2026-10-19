"""Container and stream details from ffprobe."""

import json
import shutil
import subprocess
from pathlib import Path


def probe(path: Path) -> dict:
    """Container and stream summary from ffprobe, or its error text. Never raises."""
    # ponytail: ffprobe from PATH in dev; packaging bundles it next to the sidecar.
    exe = shutil.which("ffprobe")
    if exe is None:
        return {"error": "ffprobe not found"}
    try:
        out = subprocess.run(
            [exe, "-v", "error", "-show_format", "-show_streams", "-of", "json", str(path)],
            # ffprobe writes UTF-8 and a text pipe would be read as the Windows locale instead,
            # which throws away the whole read on the first byte of a non-latin1 title. `replace`
            # over `surrogateescape`: an unreadable byte becomes U+FFFD inside a JSON string,
            # which still parses, so one bad character costs a character rather than the metadata.
            capture_output=True, encoding="utf-8", errors="replace", timeout=30,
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
            "default": bool(s.get("disposition", {}).get("default", 0)),
            "forced": bool(s.get("disposition", {}).get("forced", 0)),
            "hearing_impaired": bool(s.get("disposition", {}).get("hearing_impaired", 0)),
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
