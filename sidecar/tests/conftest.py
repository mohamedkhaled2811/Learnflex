import json

import httpx2 as httpx
import pytest
from fastapi.testclient import TestClient

from database.engine import sqlite_url
from server import create_app
from services.learner import Learner
from services.llm import LLMClient

LEARNER = Learner(native_lang="ar", target_lang="en", level="B1")


@pytest.fixture
def app(tmp_path):
    return create_app("t", sqlite_url(tmp_path / "learnflex.sqlite"), tmp_path)


@pytest.fixture
def client(app):
    return TestClient(app, headers={"Authorization": "Bearer t"})


def mock_llm(handle, **kw) -> LLMClient:
    """An LLM client whose server is `handle(request) -> httpx.Response`."""
    return LLMClient("http://m/v1", "m", transport=httpx.MockTransport(handle), **kw)


def json_reply(obj) -> httpx.Response:
    """A chat-completions response whose message is `obj` as JSON."""
    return httpx.Response(200, json={"choices": [{"message": {"content": json.dumps(obj)}}]})


def use_llm(app, monkeypatch, handle):
    """Every LLM client the app makes talks to `handle`."""
    monkeypatch.setattr(app.state.settings, "make_llm", lambda purpose: mock_llm(handle))


def open_with_subtitles(client, tmp_path, srt: str, name: str = "Movie", content: bytes = b"x" * 100) -> tuple[str, int]:
    """Opens a fake video with `srt` next to it and loads it: (media id, source id)."""
    video = tmp_path / f"{name}.mkv"
    video.write_bytes(content)
    (tmp_path / f"{name}.srt").write_text(srt)
    media = client.post("/media/open", json={"path": str(video)}).json()
    [track] = media["subtitle_sources"]
    body = {"media_id": media["media_id"], **{k: track[k] for k in ("kind", "locator", "codec", "lang")}}
    return media["media_id"], client.post("/subtitles/load", json=body).json()["source_id"]
