"""Word cards from the card pass (SPEC › Prompts and schemas › Card pass)."""

import json
import logging
import sqlite3
from pathlib import Path

from llm import LLM, InvalidOutput, LLMError

PROMPT_VERSION = 1
ROOT = Path(__file__).parent
CARD_SCHEMA = json.loads((ROOT.parent / "shared/schemas/card_pass.schema.json").read_text())
CARD_PROMPT = (ROOT / "prompts/card_pass.txt").read_text()

LANGUAGE_NAMES = {"en": "English", "ar": "Arabic", "fr": "French", "de": "German", "es": "Spanish"}

BATCH_MAX = 25
INDIVIDUAL_TRIES = 2
REPLY_TOKENS_PER_CARD = 250  # room left for each card in the reply (Arabic fields run long)

log = logging.getLogger(__name__)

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
        raise InvalidOutput(f"The model returned no card for {item['term']!r}")
    return card


def tokens(text: str) -> int:
    """SPEC › Context budget: characters ÷ 4."""
    return len(text) // 4 + 1


def items_for(candidates: list[dict], cues: list[dict], start: int = 0) -> list[dict]:
    """Card-pass input for each candidate: the term in its first line, with the lines around it.
    The id is `c<cue>-<n>`, n counting from `start` through the list, so it's unique per analysis."""
    text = {c["index"]: c["text"] for c in cues}
    return [
        {"id": f"c{c['cue']}-{n}", "term": c["term"], "line": text[c["cue"]],
         "prev": text.get(c["cue"] - 1, ""), "next": text.get(c["cue"] + 1, "")}
        for n, c in enumerate(candidates, start)
    ]


def batches(items: list[dict], profile: dict, context_length: int) -> list[list[dict]]:
    """Groups of up to 25 items that fit in the context with their replies (fewer on a small context)."""
    budget = context_length - tokens(system_prompt(profile))
    out, batch, used = [], [], 0
    for item in items:
        cost = tokens(json.dumps(item, ensure_ascii=False)) + REPLY_TOKENS_PER_CARD
        if batch and (len(batch) == BATCH_MAX or used + cost > budget):
            out.append(batch)
            batch, used = [], 0
        batch.append(item)
        used += cost
    if batch:
        out.append(batch)
    return out


async def card_batch(llm: LLM, batch: list[dict], profile: dict = DEFAULT_PROFILE) -> dict[str, dict | None]:
    """Cards for one batch by id. `keep: false` cards come back as None; items that still fail are left out.

    An item missing from the batch reply, or a batch that fails as a whole, is retried alone up to 2 times.
    A failure on a single item that isn't bad output (server down, …) is raised: the job stops there.
    """
    ids = {i["id"] for i in batch}
    got: dict[str, dict] = {}
    try:
        out = await llm.json(
            [{"role": "system", "content": system_prompt(profile)},
             {"role": "user", "content": json.dumps(batch, ensure_ascii=False)}],
            CARD_SCHEMA, "cards",
        )
        got = {c["id"]: c for c in out["items"] if c["id"] in ids}
    except LLMError as e:
        log.warning("card pass: batch of %d failed (%s); trying items one by one", len(batch), e)
    for item in batch:
        if item["id"] in got:
            continue
        for attempt in range(1, INDIVIDUAL_TRIES + 1):
            try:
                got[item["id"]] = await single_card(llm, item, profile)
                break
            except InvalidOutput as e:
                log.warning("card pass: %s %r attempt %d failed: %s", item["id"], item["term"], attempt, e)
        else:
            log.error("card pass: skipped %s %r", item["id"], item["term"])
    return {i: (c if c["keep"] else None) for i, c in got.items()}
