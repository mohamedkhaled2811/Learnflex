"""System prompts (`*.txt` here) and the JSON schemas the model's replies must match (`shared/schemas`)."""

import json
from pathlib import Path

from services.learner import Learner

PROMPTS = Path(__file__).parent
SCHEMAS = Path(__file__).parents[3] / "shared/schemas"

# Part of every deck's cache key: bump it when a prompt or schema changes, so old decks are rebuilt.
PROMPT_VERSION = 4

LANGUAGE_NAMES = {"en": "English", "ar": "Arabic", "fr": "French", "de": "German", "es": "Spanish"}


def language_name(code: str) -> str:
    return LANGUAGE_NAMES.get(code, code)


def render_prompt(name: str, learner: Learner, **fields) -> str:
    """`<name>.txt` with the learner's languages and level filled in, plus any extra `fields`."""
    return (PROMPTS / f"{name}.txt").read_text().format(
        target_name=language_name(learner.target_lang),
        native_name=language_name(learner.native_lang),
        level=learner.level,
        **fields,
    )


def load_schema(name: str) -> dict:
    return json.loads((SCHEMAS / f"{name}.schema.json").read_text())
