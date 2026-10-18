"""Cuts the cues into chunks: the pieces a deck is translated in, one LLM round at a time."""

CHUNK_SIZE = 40


def chunk_bounds(cue_count: int, size: int = CHUNK_SIZE) -> list[tuple[int, int]]:
    """(first, end) cue index of each chunk, end exclusive."""
    return [(i, min(i + size, cue_count)) for i in range(0, cue_count, size)]
