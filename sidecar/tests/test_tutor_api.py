import json

import httpx2 as httpx
import pytest
from sqlalchemy import create_engine, text

from conftest import open_with_subtitles, use_llm

SRT = """1
00:00:01,000 --> 00:00:02,000
The whole plan was insane.

2
00:00:03,000 --> 00:00:04,000
I can't believe you pulled it off.

3
00:01:00,000 --> 00:01:02,000
The butler did it.
"""


def sse(*pieces):
    chunks = [{"choices": [{"delta": {"content": p}}]} for p in pieces]
    return "".join(f"data: {json.dumps(c, ensure_ascii=False)}\n\n" for c in chunks) + "data: [DONE]\n\n"


@pytest.fixture
def chat(app, client, tmp_path, monkeypatch):
    media_id, source_id = open_with_subtitles(client, tmp_path, SRT, name="Heist")
    sent, replies = [], []

    def handle(request):
        sent.append(json.loads(request.content))
        status, body = replies.pop(0)
        return httpx.Response(status, text=body, headers={"content-type": "text/event-stream"})

    use_llm(app, monkeypatch, handle)

    def ask(question, position_ms=5000, **kw):
        body = {"media_id": media_id, "source_id": source_id, "position_ms": position_ms, "question": question, **kw}
        with client.stream("POST", "/chat", json=body) as r:
            text = "".join(r.iter_text())
        return [json.loads(line[6:]) for line in text.splitlines() if line.startswith("data: ")]

    return ask, sent, replies, tmp_path / "learnflex.sqlite"


def test_answer_streams_and_follow_ups_keep_context(chat):
    ask, sent, replies, db = chat
    replies.append((200, sse("يعني ", "نجح.")))
    events = ask("What does it mean?", selection="pulled it off")
    assert [e.get("delta") for e in events[:-1]] == ["يعني ", "نجح."] and events[-1] == {"done": True}

    system = sent[0]["messages"][0]["content"]
    assert '"Heist"' in system and "pulled it off" in system
    assert "butler" not in system  # 1:00 is after the position: spoiler-safe
    assert sent[0]["stream"] is True

    replies.append((200, sse("نعم.")))
    ask("Is it informal?")
    roles = [(m["role"], m["content"]) for m in sent[1]["messages"][1:]]
    assert roles == [
        ("user", "Selected: pulled it off\n\nWhat does it mean?"),
        ("assistant", "يعني نجح."),
        ("user", "Is it informal?\n\n(Answer in Arabic.)"),
    ]


def test_model_error_becomes_an_error_event_and_no_answer_is_stored(chat):
    ask, _, replies, db = chat
    replies.append((500, "boom"))
    events = ask("Hello?")
    assert "error" in events[-1] and "500" in events[-1]["error"]
    with create_engine(f"sqlite:///{db}").connect() as conn:
        assert [r[0] for r in conn.execute(text("SELECT role FROM chat_messages"))] == ["user"]
