"""Cuts the cues into chunks: the pieces a deck is translated in, one LLM round at a time."""

CHUNK_SIZE = 40
OVERLAP = 5  # the expression finder sees the end of the previous chunk, so expressions across the cut are found


def chunk_bounds(cue_count: int, size: int = CHUNK_SIZE) -> list[tuple[int, int]]:
    """(first, end) cue index of each chunk, end exclusive. Chunks don't overlap; see `with_overlap`."""
    return [(i, min(i + size, cue_count)) for i in range(0, cue_count, size)]


def with_overlap(first: int, end: int, overlap: int = OVERLAP) -> range:
    """The cue indexes the expression finder sees for a chunk: the chunk plus the lines just before it."""
    return range(max(first - overlap, 0), end)
