"""Pulls an embedded subtitle track out of a video with ffmpeg."""

import shutil
import subprocess
from pathlib import Path

WINDOW_TIMEOUT = 300  # a stretch of a film is minutes of reading, not hours
WHOLE_FILE_TIMEOUT = 900  # when the length is unknown and the one read is the whole film


def extract_track(video: Path, index: int, codec: str, start_ms: int = 0,
                  duration_ms: int | None = None) -> bytes:
    """One stretch of an embedded text track, from `start_ms` for `duration_ms` — the rest of the film when
    that is None. Times are the film's own, not the stretch's: `-copyts` keeps them, because a seek lands on
    a keyframe and the timestamps ffmpeg would count from there are not the ones asked for. ASS stays ASS;
    every other text codec becomes SRT."""
    exe = shutil.which("ffmpeg")
    if exe is None:
        raise RuntimeError("ffmpeg not found")
    fmt = "ass" if codec in ("ass", "ssa") else "srt"
    args = [exe, "-v", "error"]
    if start_ms:
        args += ["-ss", f"{start_ms / 1000:.3f}", "-copyts"]
    args += ["-i", str(video)]
    if duration_ms is not None:
        args += ["-to", f"{(start_ms + duration_ms) / 1000:.3f}"]
    args += ["-map", f"0:{index}", "-c:s", fmt, "-f", fmt, "pipe:1"]
    timeout = WINDOW_TIMEOUT if duration_ms is not None else WHOLE_FILE_TIMEOUT
    out = subprocess.run(args, capture_output=True, timeout=timeout)
    if out.returncode != 0:
        raise RuntimeError(out.stderr.decode(errors="replace").strip() or "ffmpeg failed")
    return out.stdout
