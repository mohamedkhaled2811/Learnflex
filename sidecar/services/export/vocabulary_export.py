"""Saved words as a CSV file or as an Obsidian collection (one Markdown note per word, plus an index note).

An entry here is the dict `VocabularyController` lists: term, translation, explanation, sentence, kind,
status, ipa, notes, media_title, start_ms, created_at.
"""

import csv
import io
import json
import re
from datetime import datetime

CSV_COLUMNS = ("term", "translation", "explanation", "sentence", "kind", "status", "ipa", "notes", "film",
               "timestamp", "saved")
_UNSAFE = re.compile(r'[\\/:*?"<>|#^\[\]]')  # not allowed in file names, or special in Obsidian links


def clock(ms: int | None) -> str:
    if ms is None:
        return ""
    s = ms // 1000
    return f"{s // 3600:02}:{s // 60 % 60:02}:{s % 60:02}"


def _row(e: dict) -> dict:
    return {**{c: e.get(c) or "" for c in CSV_COLUMNS}, "film": e.get("media_title") or "",
            "timestamp": clock(e.get("start_ms")), "saved": datetime.fromtimestamp(e["created_at"]).date().isoformat()}


def to_csv(entries: list[dict]) -> str:
    out = io.StringIO()
    writer = csv.DictWriter(out, CSV_COLUMNS)
    writer.writeheader()
    writer.writerows(_row(e) for e in entries)
    return out.getvalue()


def note_name(text: str) -> str:
    return _UNSAFE.sub("", text).strip(" .")[:100] or "word"


def _bold_term(sentence: str, term: str) -> str:
    return re.sub(re.escape(term), lambda m: f"**{m.group(0)}**", sentence, count=1, flags=re.IGNORECASE)


def _note(e: dict, row: dict) -> str:
    # JSON strings are valid YAML, so json.dumps quotes any text safely.
    front = {"translation": e["translation"], "kind": e["kind"], "status": e["status"], "ipa": e.get("ipa"),
             "film": row["film"], "timestamp": row["timestamp"], "saved": row["saved"]}
    lines = ["---", *(f"{k}: {json.dumps(v, ensure_ascii=False)}" for k, v in front.items() if v),
             f"tags: [learnflex, learnflex/{e['kind']}, learnflex/{e['status']}]", "---",
             f"# {e['term']}", "", f"**{e['translation']}**", "", e["explanation"], ""]
    if e["sentence"]:
        source = " · ".join(x for x in (row["film"], row["timestamp"]) if x)
        lines += [f"> {_bold_term(e['sentence'], e['term'])}", *([f"> — {source}"] if source else []), ""]
    if e.get("notes"):
        lines += ["## Notes", "", e["notes"], ""]
    return "\n".join(lines)


def obsidian_notes(entries: list[dict], index_title: str) -> dict[str, str]:
    """{file name: Markdown}: a note per word and an index note named `index_title`, linking them by film."""
    notes: dict[str, str] = {}
    taken: set[str] = {note_name(index_title).casefold()}
    by_film: dict[str, list[str]] = {}
    for e in entries:
        name = base = note_name(e["term"])
        n = 2
        while name.casefold() in taken:  # Windows and macOS file names ignore case
            name, n = f"{base} ({n})", n + 1
        taken.add(name.casefold())
        row = _row(e)
        notes[f"{name}.md"] = _note(e, row)
        by_film.setdefault(row["film"] or "No film", []).append(f"- [[{name}]] · {e['translation']}")
    index = [f"# {index_title}", "", f"{len(entries)} words, exported from Learnflex.", ""]
    for film, links in by_film.items():
        index += [f"## {film}", "", *links, ""]
    notes[f"{note_name(index_title)}.md"] = "\n".join(index)
    return notes
