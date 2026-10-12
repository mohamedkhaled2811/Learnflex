"""Hides what isn't speech, so word picking and expression finding see dialogue only."""

import re

SOUND = re.compile(r"\[[^\]\n]*\]|\([^)\n]*\)")  # [door slams], (laughs)
SONG = re.compile(r"[♪♫][^\n]*")  # from the first note to the end of the line
SPEAKER = re.compile(r"^[ \t]*-?[ \t]*[A-Z][A-Z0-9 .'-]*:[ \t]*", re.M)  # JOHN:


def blank_non_dialogue(text: str) -> str:
    """Sound descriptions, song lines and speaker labels replaced by spaces, so character offsets still match `text`."""
    for pattern in (SOUND, SONG, SPEAKER):
        text = pattern.sub(lambda m: " " * len(m.group()), text)
    return text
