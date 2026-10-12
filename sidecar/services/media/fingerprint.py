"""The media id: one id per file content, so renaming or moving a file keeps its data."""

import hashlib
from pathlib import Path

CHUNK = 4 * 1024 * 1024


def fingerprint(path: Path) -> str:
    """SHA-256 of the file size (decimal) plus its first and last 4 MB."""
    size = path.stat().st_size
    h = hashlib.sha256(str(size).encode())
    with path.open("rb") as f:
        h.update(f.read(CHUNK))
        f.seek(max(size - CHUNK, 0))
        h.update(f.read(CHUNK))
    return h.hexdigest()
