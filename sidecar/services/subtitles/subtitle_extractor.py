"""Pulls an embedded subtitle track out of a video with ffmpeg."""

import shutil
import subprocess
from pathlib import Path


def extract_track(video: Path, index: int, codec: str) -> bytes:
    """One embedded text track. ASS stays ASS; every other text codec becomes SRT."""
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
