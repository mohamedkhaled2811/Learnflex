import json

import httpx2 as httpx
import keyring
import pytest
from fastapi.testclient import TestClient
from keyring.backend import KeyringBackend

from services.llm import LLMClient


class MemoryKeyring(KeyringBackend):
    priority = 1

    def __init__(self):
        self.store = {}

    def get_password(self, service, username):
        return self.store.get((service, username))

    def set_password(self, service, username, password):
        self.store[(service, username)] = password

    def delete_password(self, service, username):
        self.store.pop((service, username))


@pytest.fixture
def ring():
    before = keyring.get_keyring()
    mem = MemoryKeyring()
    keyring.set_keyring(mem)
    yield mem
    keyring.set_keyring(before)


@pytest.fixture
def db(tmp_path):
    return tmp_path / "learnflex.sqlite"


@pytest.fixture
def client(app, ring):
    return TestClient(app, headers={"Authorization": "Bearer t"})


def test_defaults_then_partial_update(client):
    s = client.get("/settings").json()
    assert (s["preset"], s["base_url"], s["remote"], s["api_key_set"]) == ("ollama", "http://localhost:11434/v1", False, False)
    s = client.put("/settings", json={"analysis_model": "llama3.1:latest"}).json()
    assert s["analysis_model"] == "llama3.1:latest" and s["temperature_chat"] == 0.5
    assert client.put("/settings", json={"nope": 1}).status_code == 422


def test_ui_language_defaults_to_english_and_round_trips(client):
    assert client.get("/settings").json()["ui_language"] == "en"
    assert client.put("/settings", json={"ui_language": "ar"}).json()["ui_language"] == "ar"


def test_api_key_lives_in_the_keychain_only(client, ring, db):
    s = client.put("/settings", json={"preset": "openai", "base_url": "https://api.openai.com/v1", "api_key": "sk-123"}).json()
    assert s["remote"] is True and s["api_key_set"] is True and "api_key" not in s
    assert ring.store == {("learnflex", "https://api.openai.com/v1"): "sk-123"}
    assert b"sk-123" not in db.read_bytes()
    assert client.put("/settings", json={"api_key": ""}).json()["api_key_set"] is False


def fake_server(models, reject_json_schema=False):
    def handle(request):
        if request.url.path.endswith("/models"):
            return httpx.Response(200, json={"data": [{"id": m} for m in models]})
        fmt = json.loads(request.content).get("response_format", {})
        if reject_json_schema and fmt.get("type") == "json_schema":
            return httpx.Response(400, text="unsupported response_format")
        return httpx.Response(200, json={"choices": [{"message": {"content": '{"ok": true}'}}]})

    return httpx.MockTransport(handle)


def use_server(app, monkeypatch, transport):
    monkeypatch.setattr(app.state.settings, "client_class", lambda *a, **kw: LLMClient(*a, transport=transport, **kw))


def test_connection_stores_the_json_mode_that_worked(app, client, monkeypatch):
    use_server(app, monkeypatch, fake_server(["llama3.1:latest"], reject_json_schema=True))
    body = {"base_url": "http://localhost:11434/v1", "model": "llama3.1:latest"}
    assert client.post("/llm/test", json=body).json() == {"ok": True, "models": ["llama3.1:latest"], "mode": "json_object"}
    client.put("/settings", json={"analysis_model": "llama3.1:latest"})
    llm = app.state.settings.make_llm("chat")  # chat model empty → analysis model
    assert (llm.model, llm.mode, llm.temperature) == ("llama3.1:latest", "json_object", 0.5)


def test_missing_model_suggests_ollama_pull(app, client, monkeypatch):
    use_server(app, monkeypatch, fake_server(["llama3.1:latest"]))
    r = client.post("/llm/test", json={"base_url": "http://localhost:11434/v1", "model": "qwen3:8b"}).json()
    assert r["ok"] is False and r["hint"] == "ollama pull qwen3:8b"


def test_unreachable_server_is_reported_not_raised(client):
    r = client.post("/llm/test", json={"base_url": "http://127.0.0.1:9/v1"}).json()
    assert r["ok"] is False and "Can't reach" in r["error"]
