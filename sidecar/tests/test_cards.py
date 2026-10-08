import json

import httpx2 as httpx
import pytest
from fastapi.testclient import TestClient

import main
from db import migrate
from llm import LLM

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
