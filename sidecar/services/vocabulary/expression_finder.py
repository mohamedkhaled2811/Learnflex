"""Finds idioms, phrasal verbs, slang and fixed expressions in subtitle lines with the LLM.

The model gets numbered lines and returns a line number plus the exact text. Text that isn't really in
that line (ignoring case) is thrown away, so invented expressions never get in.
"""

import logging
import re

from services.learner import Learner
from services.llm import LLMClient
from services.prompts import load_schema, render_prompt
from services.subtitles import blank_non_dialogue

SCHEMA = load_schema("expression_finder")

log = logging.getLogger(__name__)


class ExpressionFinder:
    def __init__(self, llm: LLMClient, learner: Learner):
        self.llm = llm
        self.learner = learner

    async def ask_model(self, cues: list[dict]) -> list[dict]:
        """The model's raw {cue, text, type} items for these cues. LLMError goes to the caller."""
        lines = ((c["index"], _flatten(blank_non_dialogue(c["text"]))) for c in cues)
        messages = [
            {"role": "system", "content": render_prompt("expression_finder", self.learner)},
            {"role": "user", "content": "\n".join(f"[{i}] {text}" for i, text in lines if text)},
        ]
        return (await self.llm.json(messages, SCHEMA, "expressions"))["items"]


def keep_real_expressions(items: list[dict], cues: list[dict], skip: set[str] = frozenset()) -> list[dict]:
    """The model's items that really are in their line, grouped by text, with every line each one is in.

    Returns the same shape as picked words ({lemma, term, type, cue, occurrences}) so both become cards alike.
    `cues` should be all the cues, so later repeats are found. Lemmas in `skip` are left out.
    """
    by_index = {c["index"]: c for c in cues}
    found: dict[str, dict] = {}
    for item in items:
        cue = by_index.get(item["cue"])
        if not (cue and locate(cue["text"], item["text"])):
            log.info("expression %r is not in line %s, dropped", item["text"], item["cue"])
            continue
        lemma = _flatten(item["text"]).lower()
        if lemma not in skip and lemma not in found:
            found[lemma] = {"lemma": lemma, "type": item["type"]}
    for expression in found.values():
        # ponytail: exact repeats only; "pull it off" won't mark a later "pulled it off".
        expression["occurrences"] = [
            {"cue": cue["index"], "start": s, "end": e, "text": cue["text"][s:e]}
            for cue in cues if (span := locate(cue["text"], expression["lemma"])) for s, e in [span]
        ]
        first = expression["occurrences"][0]
        expression["cue"], expression["term"] = first["cue"], first["text"]
    return sorted(found.values(), key=lambda e: e["cue"])


def locate(text: str, phrase: str) -> tuple[int, int] | None:
    """Where `phrase` is in `text`, ignoring case and treating any run of whitespace as one space."""
    words = phrase.split()
    if not words:
        return None
    m = re.search(r"\s+".join(map(re.escape, words)), text, re.I)
    return m.span() if m else None


def _flatten(text: str) -> str:
    return " ".join(text.split())
