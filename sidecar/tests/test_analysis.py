import asyncio
import json

import httpx2 as httpx
import pytest
from fastapi.testclient import TestClient

import analysis
import cards
import main
from cards import DEFAULT_PROFILE as PROFILE
from db import migrate, session
from llm import LLM

TEXTS = {2: "What a scoundrel.", 30: "Let us call it a day.", 50: "He was reluctant.",
         60: "A ruthless scoundrel again.", 77: "Such perfidious serendipity."}


class Crash(Exception):
    pass


def fake_model(crash_on: int | None = None):
    """A model that finds "call it a day" (plus one invented idiom) and writes a card for every id,
    with keep:false for "reluctant". It raises Crash on call number `crash_on`."""
    calls = []

    def handle(request):
        calls.append(request)
        if len(calls) == crash_on:
            raise Crash
        system, user = (m["content"] for m in json.loads(request.content)["messages"][:2])
        if "Find idioms" in system:
            lines = [l.split("] ", 1) for l in user.splitlines()]
            items = [{"cue": int(i[1:]), "text": t, "type": "idiom"}
                     for i, line in lines for t in ("call it a day", "kick the bucket") if "call it" in line]
        else:
            items = [{"id": i["id"], "term": i["term"], "lemma": i["term"], "type": "word", "translation": "t",
                      "meaning_in_context": "m", "explanation": "e", "register": "neutral", "difficulty": "B2",
                      "keep": i["term"] != "reluctant"} for i in json.loads(user)]
        return httpx.Response(200, json={"choices": [{"message": {"content": json.dumps({"items": items})}}]})

    return LLM("http://m/v1", "m", transport=httpx.MockTransport(handle)), calls


@pytest.fixture
def db(tmp_path):
    path = tmp_path / "learnflex.sqlite"
    migrate(path)
    with session(path) as conn:
        conn.execute("INSERT INTO media (id, path, created_at) VALUES ('m', '/movie.mkv', 0)")
        conn.execute("INSERT INTO subtitle_sources (id, media_id, kind, locator, content_hash) VALUES (1, 'm', 'external', '/m.srt', 'h')")
        conn.executemany("INSERT INTO cues VALUES (1, ?, ?, ?, ?, ?, NULL)", [
            (i, i * 2000, i * 2000 + 1500, TEXTS.get(i, "Nothing much here."), TEXTS.get(i, "Nothing much here."))
            for i in range(80)
        ])
    return path


def new_analysis(db, level="B1"):
    with session(db) as conn:
        return analysis.find_or_create(conn, 1, {**PROFILE, "level": level}, cards.profile_id(conn), "m")


def saved_cards(db, aid):
    with session(db) as conn:
        return [(c["term"], c["type"], [o["cue_idx"] for o in c["occurrences"]]) for c in analysis.card_rows(conn, aid)]


EXPECTED = [
    ("scoundrel", "word", [2, 60]),
    ("call it a day", "idiom", [30]),
    ("ruthless", "word", [60]),
    ("perfidious", "word", [77]),
    ("serendipity", "word", [77]),
]


def test_a_full_run_saves_cards_in_time_order_and_publishes_them(db):
    aid, status = new_analysis(db)
    llm, calls = fake_model()
    events = []
    asyncio.run(analysis.run(db, aid, llm, PROFILE, 8192, events.append))
    assert saved_cards(db, aid) == EXPECTED  # "reluctant" kept:false, "kick the bucket" invented
    assert len(calls) == 6  # 3 expression windows, 3 card batches
    published = [c["term"] for e in events if e["type"] == "cards" for c in e["cards"]]
    assert published == [t for t, _, _ in EXPECTED]
    assert events[-1] == {"type": "progress", "step": "cards", "progress": 1, "cards": 5}
    with session(db) as conn:
        assert conn.execute("SELECT status, progress FROM analyses WHERE id = ?", (aid,)).fetchone() == ("done", 1)
    with session(db) as conn:
        assert analysis.card_rows(conn, aid)[0]["occurrences"][1] == {"cue_idx": 60, "start_ms": 120_000}  # time from the cue


def test_a_crash_resumes_from_the_last_saved_batch(db):
    aid, _ = new_analysis(db)
    llm, _ = fake_model(crash_on=4)  # dies on the second window's card batch
    with pytest.raises(Crash):
        asyncio.run(analysis.run(db, aid, llm, PROFILE, 8192))
    assert [t for t, _, _ in saved_cards(db, aid)] == ["scoundrel", "call it a day"]

    llm, calls = fake_model()
    asyncio.run(analysis.run(db, aid, llm, PROFILE, 8192))
    sent = [json.loads(c.content)["messages"][1]["content"] for c in calls]
    assert len(sent) == 3 and "reluctant" in sent[0]  # the lost batch, window 3, its batch: nothing redone
    assert saved_cards(db, aid) == EXPECTED


def test_cache_key_reuses_the_row_until_an_input_changes(db):
    first = new_analysis(db)
    assert new_analysis(db) == first
    assert new_analysis(db, level="C1")[0] != first[0]


def test_api_runs_the_job_and_streams_its_events(db, monkeypatch):
    llm, _ = fake_model()
    monkeypatch.setattr(main.settings, "make_llm", lambda conn, purpose: llm)
    with TestClient(main.create_app("t", db), headers={"Authorization": "Bearer t"}) as client:
        r = client.post("/analysis/start", json={"source_id": 1})
        aid = r.json()["analysis_id"]
        with client.stream("GET", f"/analysis/{aid}/events") as s:
            events = [json.loads(l[6:]) for l in s.iter_lines() if l.startswith("data: ")]
        assert events[-1] == {"type": "status", "status": "done"}
        body = client.get(f"/analysis/{aid}/cards").json()
        assert body["status"] == "done" and len(body["cards"]) == 5
        assert client.post("/analysis/start", json={"source_id": 1}).json() == {"analysis_id": aid, "status": "done"}


def test_quiz_answers_set_word_status_and_the_comprehension_counts(db, monkeypatch):
    llm, _ = fake_model()
    monkeypatch.setattr(main.settings, "make_llm", lambda conn, purpose: llm)
    with TestClient(main.create_app("t", db), headers={"Authorization": "Bearer t"}) as client:
        aid = client.post("/analysis/start", json={"source_id": 1}).json()["analysis_id"]
        with client.stream("GET", f"/analysis/{aid}/events") as s:
            list(s.iter_lines())
        before = client.get(f"/analysis/{aid}/cards").json()
        assert {c["lemma"]: c["status"] for c in before["cards"]}["scoundrel"] is None
        # Content words: "scoundrel" ×2, "call", "day", "reluctant", "ruthless", "perfidious", "serendipity".
        assert before["comprehension"] == {"total": 8, "unknown": {
            "scoundrel": 2, "reluctant": 1, "ruthless": 1, "perfidious": 1, "serendipity": 1}}

        assert client.post("/words/status", json={"lemma": "scoundrel", "status": "known"}).status_code == 200
        assert client.post("/words/status", json={"lemma": "ruthless", "status": "unknown"}).status_code == 200
        assert client.post("/words/status", json={"lemma": "x", "status": "maybe"}).status_code == 422
        after = client.get(f"/analysis/{aid}/cards").json()
        assert {c["lemma"]: c["status"] for c in after["cards"]} == {
            "scoundrel": "known", "call it a day": None, "ruthless": "unknown", "perfidious": None, "serendipity": None}
        assert "scoundrel" not in after["comprehension"]["unknown"]
