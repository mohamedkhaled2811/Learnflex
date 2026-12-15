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
    # No context_cues on this request: legacy path, so the 1:00 line is after the
    # position and must not reach the model (spoiler-safe legacy behaviour).
    assert "butler" not in system
    assert sent[0]["stream"] is True

    replies.append((200, sse("نعم.")))
    ask("Is it informal?")
    roles = [(m["role"], m["content"]) for m in sent[1]["messages"][1:]]
    assert roles == [
        ("user", "Selected: pulled it off\n\nWhat does it mean?"),
        ("assistant", "يعني نجح."),
        ("user", "Is it informal?\n\n(Answer in Arabic.)"),
    ]


def test_supplied_context_reaches_the_model_instead_of_the_legacy_window(chat):
    ask, sent, replies, _ = chat
    replies.append((200, sse("نعم.")))
    ask("Who says the next line?", context_cues=[
        {"index": 0, "start_ms": 1000, "end_ms": 2000, "text": "supplied before line", "speaker": "Ana"},
        {"index": 1, "start_ms": 3000, "end_ms": 4000, "text": "supplied on-screen line"},
        {"index": 2, "start_ms": 60000, "end_ms": 62000, "text": "supplied following line", "speaker": "Ben"},
    ])
    system = sent[0]["messages"][0]["content"]
    assert "[00:01] Ana: supplied before line" in system
    assert "[00:03] supplied on-screen line" in system
    assert "[01:00] Ben: supplied following line" in system  # following cue, after the position
    assert "whole plan was insane" not in system  # in the DB/legacy window, but not supplied
    assert "Transcript:" in system and "Transcript up to now:" not in system


def test_empty_context_cues_keep_the_legacy_spoiler_safe_window(chat):
    ask, sent, replies, _ = chat
    replies.append((200, sse("نعم.")))
    ask("What happened?", context_cues=[])
    system = sent[0]["messages"][0]["content"]
    assert "whole plan was insane" in system  # legacy window up to the position
    assert "butler" not in system  # after the position: still excluded on the legacy path


def test_model_error_becomes_an_error_event_and_no_answer_is_stored(chat):
    ask, _, replies, db = chat
    replies.append((500, "boom"))
    events = ask("Hello?")
    assert "error" in events[-1] and "500" in events[-1]["error"]
    with create_engine(f"sqlite:///{db}").connect() as conn:
        assert [r[0] for r in conn.execute(text("SELECT role FROM chat_messages"))] == ["user"]
