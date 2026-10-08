"""Media identity: one id per file content, so renames and moves keep their data."""

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

CHUNK = 4 * 1024 * 1024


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
