"""A still from a video, taken by ffmpeg into the app's own cache."""

import hashlib
import shutil
import subprocess
from pathlib import Path

STILL_TIMEOUT = 30  # one frame, seeked straight to it: seconds, never minutes
WIDTH = 640  # the widest a library frame draws, with room to spare


def thumbnail_path(video: Path, folder: Path) -> Path:
    """Where `video`'s still lives in `folder`, named by the file's path so it
    is found again on the next read without asking ffmpeg."""
    return folder / f"{hashlib.sha256(str(video).encode()).hexdigest()}.jpg"


def capture_thumbnail(video: Path, folder: Path, duration_s: float | None) -> Path | None:
    """The still for `video` in `folder`, taken a tenth of the way in — past
    the logos and titles an opening still would show. A still already there
    and newer than the file is kept. None when ffmpeg cannot take one: no
    ffmpeg, a file it cannot read, a timeout. Never raises."""
    still = thumbnail_path(video, folder)
    try:
        if still.exists() and still.stat().st_mtime >= video.stat().st_mtime:
            return still
        exe = shutil.which("ffmpeg")
        if exe is None:
            return None
        at = duration_s * 0.1 if duration_s else 10.0
        folder.mkdir(parents=True, exist_ok=True)
        # Written beside its place and moved over it, so a read never meets
        # a half-written still. It keeps the .jpg end: ffmpeg takes the
        # format from the name it is given.
        tmp = still.with_name(f"{still.stem}.tmp.jpg")
        out = subprocess.run(
            [exe, "-v", "error", "-ss", f"{at:.3f}", "-i", str(video),
             "-frames:v", "1", "-vf", f"scale={WIDTH}:-2", "-q:v", "3", str(tmp)],
            capture_output=True, timeout=STILL_TIMEOUT,
        )
        if out.returncode != 0 or not tmp.exists() or tmp.stat().st_size == 0:
            tmp.unlink(missing_ok=True)
            return None
        tmp.replace(still)
        return still
    except (OSError, subprocess.TimeoutExpired):
        return None
