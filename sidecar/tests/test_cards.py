import asyncio
import json

import httpx2 as httpx
import pytest
from fastapi.testclient import TestClient

import main
from db import migrate
from cards import BATCH_MAX, DEFAULT_PROFILE as PROFILE, batches, card_batch, items_for
from llm import LLM, LLMError

SRT = """1
00:00:01,000 --> 00:00:02,000
The whole plan was insane.

2
00:00:03,000 --> 00:00:04,000
I can't believe you pulled it off.

3
00:00:05,000 --> 00:00:06,000
Drinks are on me.
"""


def card(id_, **kw):
    return {
        "id": id_, "term": "pulled it off", "lemma": "pull off", "type": "phrasal_verb",
        "translation": "نجحت في ذلك", "meaning_in_context": "نجحت رغم الصعوبة",
        "explanation": "يقال عند إنجاز شيء صعب.", "register": "informal", "difficulty": "B2", "keep": True, **kw,
    }


@pytest.fixture
def setup(tmp_path, monkeypatch):
    db = tmp_path / "learnflex.sqlite"
    migrate(db)
    client = TestClient(main.create_app("t", db), headers={"Authorization": "Bearer t"})
    video = tmp_path / "Movie.mkv"
    video.write_bytes(b"x" * 100)
    (tmp_path / "Movie.srt").write_text(SRT)
    media = client.post("/media/open", json={"path": str(video)}).json()
    [src] = media["subtitle_sources"]
    loaded = client.post("/subtitles/load", json={"media_id": media["media_id"], **{k: src[k] for k in ("kind", "locator", "codec", "lang")}}).json()

    sent = []

    def use_model(*replies):
        def handle(request):
            sent.append(json.loads(request.content))
            return httpx.Response(200, json={"choices": [{"message": {"content": json.dumps(replies[len(sent) - 1])}}]})

        monkeypatch.setattr(main.settings, "make_llm", lambda conn, purpose: LLM("http://m/v1", "m", transport=httpx.MockTransport(handle)))

    return client, loaded["source_id"], sent, use_model


def test_card_for_a_clicked_word_uses_its_line_and_neighbours(setup):
    client, source_id, sent, use_model = setup
    use_model({"items": [card("c1-1", keep=False)]})
    r = client.post("/cards/single", json={"source_id": source_id, "cue_index": 1, "term": "pulled"})
    assert r.status_code == 200
    assert r.json()["translation"] == "نجحت في ذلك"  # keep:false is ignored on demand

    system, user = sent[0]["messages"][:2]
    assert "Arabic-speaking learner at level B1" in system["content"]
    assert json.loads(user["content"]) == [{
        "id": "c1-1", "term": "pulled", "line": "I can't believe you pulled it off.",
        "prev": "The whole plan was insane.", "next": "Drinks are on me.",
    }]


def test_a_card_for_another_id_is_an_error(setup):
    client, source_id, _, use_model = setup
    use_model({"items": [card("c9-1")]})
    r = client.post("/cards/single", json={"source_id": source_id, "cue_index": 1, "term": "pulled"})
    assert r.status_code == 502


def test_unknown_line_is_404(setup):
    client, source_id, _, use_model = setup
    use_model()
    assert client.post("/cards/single", json={"source_id": source_id, "cue_index": 99, "term": "x"}).status_code == 404


def test_no_model_chosen_is_409(tmp_path):
    db = tmp_path / "l.sqlite"
    migrate(db)
    client = TestClient(main.create_app("t", db), headers={"Authorization": "Bearer t"})
    with main.session(db) as conn:
        conn.execute("INSERT INTO media (id, path, created_at) VALUES ('m', '/x', 0)")
        conn.execute("INSERT INTO subtitle_sources (id, media_id, kind, locator, content_hash) VALUES (1, 'm', 'external', '/x.srt', 'h')")
        conn.execute("INSERT INTO cues VALUES (1, 0, 0, 1000, 'Hi', 'Hi', NULL)")
    r = client.post("/cards/single", json={"source_id": 1, "cue_index": 0, "term": "Hi"})
    assert r.status_code == 409 and "Settings" in r.json()["detail"]


# Card pass (P2-3)


def items(n):
    return [{"id": f"c{i}-{i}", "term": f"word{i}", "line": "A line.", "prev": "", "next": ""} for i in range(n)]


def test_items_carry_the_first_line_and_its_neighbours():
    cues = [{"index": i, "text": t} for i, t in enumerate(["Before.", "I pulled it off.", "After."])]
    candidates = [{"term": "pulled it off", "cue": 1}, {"term": "After", "cue": 2}]
    assert items_for(candidates, cues) == [
        {"id": "c1-0", "term": "pulled it off", "line": "I pulled it off.", "prev": "Before.", "next": "After."},
        {"id": "c2-1", "term": "After", "line": "After.", "prev": "I pulled it off.", "next": ""},
    ]


def test_batches_hold_at_most_25_and_fit_the_context():
    assert [len(b) for b in batches(items(60), PROFILE, 100_000)] == [25, 25, 10]
    small = batches(items(60), PROFILE, 4096)
    assert all(len(b) < BATCH_MAX for b in small) and sum(map(len, small)) == 60
    assert [len(b) for b in batches(items(2), PROFILE, 10)] == [1, 1]  # never an empty batch


def run_batch(batch, *replies):
    """card_batch against a fake server that answers with `replies` in turn (an int is an HTTP status)."""
    sent = []

    def handle(request):
        sent.append(json.loads(request.content))
        reply = replies[len(sent) - 1]
        if isinstance(reply, int):
            return httpx.Response(reply)
        return httpx.Response(200, json={"choices": [{"message": {"content": json.dumps(reply)}}]})

    llm = LLM("http://m/v1", "m", transport=httpx.MockTransport(handle), sleep=lambda s: asyncio.sleep(0))
    return asyncio.run(card_batch(llm, batch, PROFILE)), sent


def test_keep_false_is_dropped_and_missing_ids_are_retried_alone():
    batch = items(3)
    out, sent = run_batch(
        batch,
        {"items": [card("c0-0"), card("c1-1", keep=False), card("zzz")]},  # c2-2 missing, zzz unknown
        {"items": [card("c2-2")]},
    )
    assert out == {"c0-0": card("c0-0"), "c1-1": None, "c2-2": card("c2-2")}
    assert json.loads(sent[1]["messages"][1]["content"]) == [batch[2]]


def test_items_that_keep_failing_are_skipped_after_two_tries():
    bad = {"items": []}  # valid JSON, but no card for the id
    out, sent = run_batch(items(1), {"nope": 1}, {"nope": 1}, {"nope": 1}, bad, bad)
    assert out == {} and len(sent) == 5  # batch (1 + 2 fix-ups), then 2 single tries


def test_a_server_failure_on_a_single_item_stops_the_pass():
    with pytest.raises(LLMError):
        run_batch(items(1), 404, 404)
