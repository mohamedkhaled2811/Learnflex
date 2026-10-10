"""Step 3 of the pre-watch analysis: idioms, phrasal verbs, slang and fixed expressions (LLM).

The model sees windows of numbered lines and returns a line number plus the exact text. Anything
not found in that line (case-insensitive) is thrown away, so invented expressions never get in.
"""

import json
import logging
import re
from pathlib import Path

from cards import LANGUAGE_NAMES
from llm import LLM
from subtitles import blank_non_dialogue

ROOT = Path(__file__).parent
SCHEMA = json.loads((ROOT.parent / "shared/schemas/expression_pass.schema.json").read_text())
PROMPT = (ROOT / "prompts/expression_pass.txt").read_text()
WINDOW, OVERLAP = 40, 5

log = logging.getLogger(__name__)


def windows(cues: list[dict], size: int = WINDOW, overlap: int = OVERLAP) -> list[list[dict]]:
    """Runs of `size` cues, each starting `size - overlap` after the last, covering every cue."""
    step = size - overlap
    return [cues[i:i + size] for i in range(0, max(len(cues) - overlap, 1), step)]


def _flat(text: str) -> str:
    return " ".join(text.split())


def messages(window: list[dict], profile: dict) -> list[dict]:
    system = PROMPT.format(
        target_name=LANGUAGE_NAMES.get(profile["target_lang"], profile["target_lang"]),
        native_name=LANGUAGE_NAMES.get(profile["native_lang"], profile["native_lang"]),
        level=profile["level"],
    )
    texts = ((c["index"], _flat(blank_non_dialogue(c["text"]))) for c in window)
    lines = "\n".join(f"[{i}] {t}" for i, t in texts if t)
    return [{"role": "system", "content": system}, {"role": "user", "content": lines}]


async def find(llm: LLM, window: list[dict], profile: dict) -> list[dict]:
    """The model's expressions for one window, unchecked. LLMError and InvalidOutput go to the caller."""
    return (await llm.json(messages(window, profile), SCHEMA, "expressions"))["items"]


def locate(text: str, phrase: str) -> tuple[int, int] | None:
    """Where `phrase` sits in `text`, ignoring case and treating any run of whitespace as one space."""
    words = phrase.split()
    if not words:
        return None
    m = re.search(r"\s+".join(map(re.escape, words)), text, re.I)
    return m.span() if m else None


def check(items: list[dict], cues: list[dict], known: set[str] = frozenset()) -> list[dict]:
    """Expression candidates from the model's items: only text really in its line, grouped, every occurrence found.

    Same shape as word candidates ({lemma, term, type, cue, occurrences}) so the card pass treats both alike.
    """
    by_index = {c["index"]: c for c in cues}
    found: dict[str, dict] = {}
    for item in items:
        cue = by_index.get(item["cue"])
        span = cue and locate(cue["text"], item["text"])
        if not span:
            log.info("expression pass: %r is not in line %s, dropped", item["text"], item["cue"])
            continue
        lemma = _flat(item["text"]).lower()
        if lemma in known or lemma in found:
            continue
        found[lemma] = {"lemma": lemma, "type": item["type"]}
    for c in found.values():
        # ponytail: exact repeats only; "pull it off" won't mark a later "pulled it off".
        c["occurrences"] = [
            {"cue": cue["index"], "start": s, "end": e, "text": cue["text"][s:e]}
            for cue in cues if (span := locate(cue["text"], c["lemma"])) for s, e in [span]
        ]
        c["cue"], c["term"] = c["occurrences"][0]["cue"], c["occurrences"][0]["text"]
    return sorted(found.values(), key=lambda c: c["cue"])
