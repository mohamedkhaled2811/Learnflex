import asyncio
import json
import threading
from pathlib import Path
from types import SimpleNamespace as NS

import pytest
from fastapi.testclient import TestClient

import main
import transcribe
from db import migrate


def words(*spec):
    """(word, start, end) triples in seconds."""
    return [NS(word=w, start=s, end=e) for w, s, e in spec]


def segment(ws, text=None):
    return NS(start=ws[0].start if ws else 0, end=ws[-1].end if ws else 1,
              text=text if text is not None else "".join(w.word for w in ws), words=ws)


def test_segments_become_cues_with_word_timings():
    cues = transcribe.to_cues([segment(words((" Ask", 8.08, 8.46), (" not.", 8.46, 8.9))), segment([], text="  ")])
    assert cues == [{
        "index": 0, "start_ms": 8080, "end_ms": 8900, "text": "Ask not.", "raw_text": "Ask not.",
        "words": [{"w": "Ask", "start_ms": 8080, "end_ms": 8460}, {"w": "not.", "start_ms": 8460, "end_ms": 8900}],
    }]


def test_long_segments_split_near_the_middle_preferring_punctuation():
    jfk = words(*((" " + w, i * 0.55, i * 0.55 + 0.5) for i, w in enumerate(
        "And so, my fellow Americans, ask not what your country can do for you.".split())))  # 7.6 s
    assert [c["text"] for c in transcribe.to_cues([segment(jfk)])] == [
        "And so, my fellow Americans,", "ask not what your country can do for you."]
    chatty = words(*((" " + "x" * 20, i * 0.1, i * 0.1 + 0.1) for i in range(9)))  # 188 characters in 0.9 s
    pieces = transcribe.to_cues([segment(chatty)])
    assert len(pieces) == 3 and all(len(c["text"]) <= transcribe.MAX_CHARS for c in pieces)


class FakeModel:
    loads = []
    gate = threading.Event()  # recognition waits until the test is listening

    def __init__(self, size, **kw):
        FakeModel.loads.append((size, kw.get("local_files_only", False)))

    def transcribe(self, path, **kw):
        assert kw["language"] == "en" and kw["word_timestamps"]
        def segs():
            assert FakeModel.gate.wait(5)
            yield segment(words((" And", 0.0, 0.5), (" so.", 0.5, 0.9)))
            yield segment(words((" Ask.", 8.0, 8.5)))

        return segs(), NS(duration=11.0)


@pytest.fixture
def client(tmp_path, monkeypatch):
    monkeypatch.setattr(transcribe, "WhisperModel", FakeModel)
    FakeModel.loads.clear()
    FakeModel.gate.clear()
    db = tmp_path / "learnflex.sqlite"
    migrate(db)
    video = tmp_path / "speech.mp4"
    video.write_bytes(b"x" * 100)
    with TestClient(main.create_app("t", db), headers={"Authorization": "Bearer t"}) as c:
        c.video = str(video)
        c.media_id = c.post("/media/open", json={"path": c.video}).json()["media_id"]
        yield c


def test_progress_counts_up_with_time_left(client, tmp_path):
    FakeModel.gate.set()
    events = []
    db = tmp_path / "learnflex.sqlite"
    source = asyncio.run(transcribe.run(db, client.media_id, Path(client.video), "small", "en", tmp_path, events.append))
    assert source == transcribe.source("small", "en")
    progress = [e for e in events if e["type"] == "progress"]
    assert [round(e["progress"], 2) for e in progress] == [0, 0.08, 0.77]
    assert all(isinstance(e["seconds_left"], int) for e in progress[1:])


def test_transcribed_subtitles_are_a_cached_source_with_word_timings(client):
    FakeModel.gate.set()
    mid = client.media_id
    load = {"media_id": mid, "kind": "whisper", "locator": "small", "codec": "whisper", "lang": "en"}
    assert client.post("/subtitles/load", json=load).status_code == 404

    assert client.post("/transcribe", json={"media_id": mid}).json() == {"status": "running"}
    with client.stream("GET", f"/transcribe/{mid}/events") as s:  # done, or idle if it finished first
        last = [json.loads(l[6:]) for l in s.iter_lines() if l.startswith("data: ")][-1]
    source = transcribe.source("small", "en")
    assert last in ({"type": "status", "status": "done", "source": source}, {"type": "status", "status": "idle"})

    assert source in client.post("/media/open", json={"path": client.video}).json()["subtitle_sources"]
    cues = client.post("/subtitles/load", json=load).json()["cues"]
    assert [c["text"] for c in cues] == ["And so.", "Ask."]
    assert cues[0]["words"][1] == {"w": "so.", "start_ms": 500, "end_ms": 900}

    assert client.post("/transcribe", json={"media_id": mid}).json() == {"status": "done", "source": source}
    assert FakeModel.loads == [("small", True)]  # loaded once, from disk (the fake never needs a download)
