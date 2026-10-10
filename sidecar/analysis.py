"""The pre-watch analysis job (SPEC › Pre-watch analysis): word candidates, expressions, then cards.

The cues are worked through window by window in time order: the expression pass for the window, then
cards for the words and expressions that start in it. Every finished piece is saved in `analysis_steps`
as it completes, so a crash or a quit resumes from the last saved batch.
"""

import asyncio
import hashlib
import json
import logging
import sqlite3
import time
from pathlib import Path

import candidates
import cards
import expressions
from db import session
from llm import LLM, InvalidOutput

log = logging.getLogger(__name__)

CARD_FIELDS = ("translation", "meaning_in_context", "explanation", "example", "ipa", "register", "difficulty")
FINISHED = ("done", "failed", "cancelled")


def cache_key(media_id: str, content_hash: str, profile: dict, profile_id: int, model: str) -> str:
    """A change to any of these means a new analysis (SPEC › Caching)."""
    parts = [media_id, content_hash, profile["target_lang"], profile["native_lang"], profile["level"],
             model, cards.PROMPT_VERSION, profile_id]
    return hashlib.sha256(json.dumps(parts).encode()).hexdigest()


def find_or_create(conn: sqlite3.Connection, source_id: int, profile: dict, profile_id: int, model: str) -> tuple[int, str]:
    """The analysis row for this source, learner and model: (id, status). A new one starts as 'running'."""
    row = conn.execute("SELECT media_id, content_hash FROM subtitle_sources WHERE id = ?", (source_id,)).fetchone()
    if row is None:
        raise KeyError(f"Unknown subtitle source {source_id}")
    key = cache_key(*row, profile, profile_id, model)
    hit = conn.execute("SELECT id, status FROM analyses WHERE cache_key = ?", (key,)).fetchone()
    if hit:
        return hit
    aid = conn.execute(
        "INSERT INTO analyses (profile_id, source_id, cache_key, model, prompt_version, status, created_at)"
        " VALUES (?, ?, ?, ?, ?, 'running', ?)",
        (profile_id, source_id, key, model, cards.PROMPT_VERSION, int(time.time())),
    ).lastrowid
    return aid, "running"


def known_lemmas(conn: sqlite3.Connection, profile_id: int, lang: str) -> set[str]:
    return {r[0] for r in conn.execute(
        "SELECT lemma FROM word_status WHERE profile_id = ? AND lang = ? AND status = 'known'", (profile_id, lang))}


def card_rows(conn: sqlite3.Connection, analysis_id: int, card_ids: list[int] | None = None) -> list[dict]:
    """Cards with the learner's word status (None if never set) and their occurrences (line index and
    start time, looked up from the cues), in time order."""
    keys = ("id", "term", "lemma", "type", "first_cue_idx", *CARD_FIELDS)
    where, args = "c.analysis_id = ?", [analysis_id]
    if card_ids is not None:
        where += f" AND c.id IN ({','.join('?' * len(card_ids))})"
        args += card_ids
    rows = conn.execute(
        f"SELECT c.{', c.'.join(keys)}, w.status FROM cards c JOIN analyses a ON a.id = c.analysis_id"
        " JOIN profiles p ON p.id = a.profile_id"
        " LEFT JOIN word_status w ON w.profile_id = p.id AND w.lang = p.target_lang AND w.lemma = c.lemma"
        f" WHERE {where} ORDER BY c.first_cue_idx, c.id", args)
    out = [dict(zip((*keys, "status"), r)) for r in rows.fetchall()]
    [source_id] = conn.execute("SELECT source_id FROM analyses WHERE id = ?", (analysis_id,)).fetchone()
    for card in out:
        card["occurrences"] = [
            {"cue_idx": i, "start_ms": s}
            for i, s in conn.execute(
                "SELECT o.cue_idx, q.start_ms FROM card_occurrences o"
                " JOIN cues q ON q.source_id = ? AND q.idx = o.cue_idx WHERE o.card_id = ? ORDER BY o.cue_idx",
                (source_id, card["id"]),
            )
        ]
    return out


def comprehension(conn: sqlite3.Connection, analysis_id: int) -> dict | None:
    """{"total": content words, "unknown": {lemma: count}} for rare lemmas the learner hasn't marked known.
    The estimate is 1 − sum(unknown) ÷ total; the app recomputes it as quiz answers come in."""
    row = conn.execute("SELECT data FROM analysis_steps WHERE analysis_id = ? AND key = 'content'", (analysis_id,)).fetchone()
    if row is None:
        return None
    counts = json.loads(row[0])
    profile_id, lang = conn.execute(
        "SELECT p.id, p.target_lang FROM analyses a JOIN profiles p ON p.id = a.profile_id WHERE a.id = ?",
        (analysis_id,)).fetchone()
    known = known_lemmas(conn, profile_id, lang)
    return {"total": counts["total"], "unknown": {l: n for l, n in counts["rare"].items() if l not in known}}


def set_status(conn: sqlite3.Connection, profile_id: int, lang: str, lemma: str, status: str):
    conn.execute(
        "INSERT INTO word_status (profile_id, lang, lemma, status, updated_at) VALUES (?, ?, ?, ?, ?)"
        " ON CONFLICT(profile_id, lang, lemma) DO UPDATE SET status = excluded.status, updated_at = excluded.updated_at",
        (profile_id, lang, lemma, status, int(time.time())),
    )


def _save_step(conn: sqlite3.Connection, analysis_id: int, key: str, data):
    conn.execute("INSERT OR REPLACE INTO analysis_steps (analysis_id, key, data) VALUES (?, ?, ?)",
                 (analysis_id, key, json.dumps(data, ensure_ascii=False)))


def _save_batch(conn: sqlite3.Connection, analysis_id: int, batch: list[dict], by_id: dict, got: dict) -> list[int]:
    """Cards for one batch plus a mark for every item in it (kept, dropped or skipped). Returns new card ids."""
    new = []
    for item in batch:
        card = got.get(item["id"])
        if card is not None:
            cand = by_id[item["id"]]
            cid = conn.execute(
                f"INSERT INTO cards (analysis_id, term, lemma, type, first_cue_idx, {', '.join(CARD_FIELDS)})"
                f" VALUES (?, ?, ?, ?, ?{', ?' * len(CARD_FIELDS)})",
                (analysis_id, cand["term"], cand["lemma"], cand.get("type", "word"), cand["cue"],
                 *(card.get(f) for f in CARD_FIELDS)),
            ).lastrowid
            conn.executemany("INSERT OR IGNORE INTO card_occurrences (card_id, cue_idx) VALUES (?, ?)",
                             [(cid, o["cue"]) for o in cand["occurrences"]])
            new.append(cid)
        _save_step(conn, analysis_id, f"item:{item['id']}", card is not None)
    return new


async def run(db_path: Path, analysis_id: int, llm: LLM, profile: dict, context_length: int, publish=lambda e: None):
    """Do (or finish) one analysis. `publish` gets progress, new cards and the final status as events."""
    with session(db_path) as conn:
        source_id, profile_id = conn.execute(
            "SELECT source_id, profile_id FROM analyses WHERE id = ?", (analysis_id,)).fetchone()
        cues = [{"index": i, "start_ms": s, "text": t} for i, s, t in conn.execute(
            "SELECT idx, start_ms, text FROM cues WHERE source_id = ? ORDER BY idx", (source_id,))]
        steps = {k: json.loads(d) for k, d in conn.execute(
            "SELECT key, data FROM analysis_steps WHERE analysis_id = ?", (analysis_id,))}
        known = known_lemmas(conn, profile_id, profile["target_lang"])
        saved = conn.execute("SELECT COUNT(*) FROM cards WHERE analysis_id = ?", (analysis_id,)).fetchone()[0]

    def progress(step: str, fraction: float):
        with session(db_path) as conn:
            conn.execute("UPDATE analyses SET progress = ? WHERE id = ?", (fraction, analysis_id))
        publish({"type": "progress", "step": step, "progress": fraction, "cards": saved})

    progress("words", 0)
    words = steps.get("words")
    if words is None:  # saved once, so a resumed run works on the same list even if known words changed
        lang, level = profile["target_lang"], profile["level"]
        tokens = await asyncio.to_thread(candidates.tokenize, cues, lang)
        words = candidates.select(tokens, lang, level, known)
        with session(db_path) as conn:
            _save_step(conn, analysis_id, "content", candidates.content_counts(tokens, lang, level))
            _save_step(conn, analysis_id, "words", words)

    wins = expressions.windows(cues) if cues else []
    seen = known | {w["lemma"] for w in words}  # an expression the model gives as a single word may have a card already
    counter = 0  # numbers the items across windows, so ids are unique and the same on every run
    for k, win in enumerate(wins):
        raw = steps.get(f"expr:{k}")
        if raw is None:
            progress("expressions", k / len(wins))
            try:
                raw = await expressions.find(llm, win, profile)
            except InvalidOutput as e:
                log.error("expression pass: window %d skipped: %s", k, e)
                raw = []
            with session(db_path) as conn:
                _save_step(conn, analysis_id, f"expr:{k}", raw)
        found = expressions.check(raw, cues, seen)
        seen |= {e["lemma"] for e in found}

        end = wins[k + 1][0]["index"] if k + 1 < len(wins) else float("inf")
        chunk = [w for w in words if win[0]["index"] <= w["cue"] < end] + found
        items = cards.items_for(chunk, cues, start=counter)
        counter += len(items)
        by_id = {i["id"]: c for i, c in zip(items, chunk)}
        todo = [i for i in items if f"item:{i['id']}" not in steps]
        for batch in cards.batches(todo, profile, context_length):
            progress("cards", k / len(wins))
            got = await cards.card_batch(llm, batch, profile)
            with session(db_path) as conn:
                new = _save_batch(conn, analysis_id, batch, by_id, got)
                rows = card_rows(conn, analysis_id, new)
            saved += len(new)
            if rows:
                publish({"type": "cards", "cards": rows})

    progress("cards", 1)
    with session(db_path) as conn:
        conn.execute("UPDATE analyses SET status = 'done' WHERE id = ?", (analysis_id,))
