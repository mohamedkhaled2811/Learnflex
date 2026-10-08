"""Media identity: one id per file content, so renames and moves keep their data."""

import hashlib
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
