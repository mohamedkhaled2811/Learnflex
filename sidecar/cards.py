"""Word cards from the card pass (SPEC › Prompts and schemas › Card pass)."""

import json
import sqlite3
from pathlib import Path

from llm import LLM, LLMError

PROMPT_VERSION = 1
ROOT = Path(__file__).parent
CARD_SCHEMA = json.loads((ROOT.parent / "shared/schemas/card_pass.schema.json").read_text())
CARD_PROMPT = (ROOT / "prompts/card_pass.txt").read_text()

LANGUAGE_NAMES = {"en": "English", "ar": "Arabic", "fr": "French", "de": "German", "es": "Spanish"}

# ponytail: one fixed learner until profiles exist (P3-1); then this comes from the profile row.
DEFAULT_PROFILE = {"target_lang": "en", "native_lang": "ar", "level": "B1"}


def profile_id(conn: sqlite3.Connection) -> int:
    """The one learner's row, created on first use (chat messages and word status point at it)."""
    p = DEFAULT_PROFILE
    conn.execute(
        "INSERT OR IGNORE INTO profiles (id, name, native_lang, target_lang, level, created_at)"
        " VALUES (1, 'Me', ?, ?, ?, 0)",
        (p["native_lang"], p["target_lang"], p["level"]),
    )
    return 1


def system_prompt(profile: dict) -> str:
    return CARD_PROMPT.format(
        target_name=LANGUAGE_NAMES.get(profile["target_lang"], profile["target_lang"]),
        native_name=LANGUAGE_NAMES.get(profile["native_lang"], profile["native_lang"]),
        level=profile["level"],
    )


def item_for(conn: sqlite3.Connection, source_id: int, cue_index: int, term: str) -> dict:
    """The card-pass input for one term: its line and the lines around it."""
    rows = dict(conn.execute(
        "SELECT idx, text FROM cues WHERE source_id = ? AND idx BETWEEN ? AND ?",
        (source_id, cue_index - 1, cue_index + 1),
    ).fetchall())
    if cue_index not in rows:
        raise KeyError(f"No line {cue_index} in subtitle source {source_id}")
    return {
        "id": f"c{cue_index}-1",
        "term": term,
        "line": rows[cue_index],
        "prev": rows.get(cue_index - 1, ""),
        "next": rows.get(cue_index + 1, ""),
    }


async def single_card(llm: LLM, item: dict, profile: dict = DEFAULT_PROFILE) -> dict:
    """One card on demand. The learner asked for it, so `keep: false` is ignored."""
    out = await llm.json(
        [
            {"role": "system", "content": system_prompt(profile)},
            {"role": "user", "content": json.dumps([item], ensure_ascii=False)},
        ],
        CARD_SCHEMA,
        "cards",
    )
    card = next((c for c in out["items"] if c["id"] == item["id"]), None)
    if card is None:
        raise LLMError(f"The model returned no card for {item['term']!r}")
    return card
