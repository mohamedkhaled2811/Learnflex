import json

import httpx2 as httpx
import keyring
import pytest
from fastapi.testclient import TestClient
from keyring.backend import KeyringBackend

from database.engine import sqlite_url
from repositories import SettingsRepository
from server import create_app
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
def client(app, ring):
    return TestClient(app, headers={"Authorization": "Bearer t"})


def test_defaults_then_partial_update(client):
    s = client.get("/settings").json()
    assert (s["preset"], s["base_url"], s["remote"], s["api_key_set"]) == ("ollama", "http://localhost:11434/v1", False, False)
    assert s["llm_trace_enabled"] is False
    assert s["llm_trace_log_path"] == str(client.app.state.llm_trace_sink.path)
    assert not client.app.state.llm_trace_sink.path.exists()
    s = client.put("/settings", json={"analysis_model": "llama3.1:latest"}).json()
    assert s["analysis_model"] == "llama3.1:latest" and s["temperature_chat"] == 0.5
    assert client.put("/settings", json={"nope": 1}).status_code == 422


def test_llm_trace_setting_is_live_and_persists(client, app, tmp_path):
    sink = client.app.state.llm_trace_sink
    assert sink.enabled is False

    assert client.put("/settings", json={"llm_trace_enabled": True}).json()["llm_trace_enabled"] is True
    assert sink.enabled is True
    with app.state.settings.sessions.begin() as s:
        assert SettingsRepository(s).get("llm_trace_enabled", False) is True

    assert client.put("/settings", json={"llm_trace_enabled": False}).json()["llm_trace_enabled"] is False
    assert sink.enabled is False

    restarted = create_app("t", sqlite_url(tmp_path / "learnflex.sqlite"), tmp_path)
    try:
        assert restarted.state.llm_trace_sink.enabled is False
    finally:
        restarted.state.llm_trace_sink.close()


def test_trace_setting_requires_a_boolean(client):
    assert client.put("/settings", json={"llm_trace_enabled": "yes"}).status_code == 422


def test_api_key_lives_in_the_keychain_only(client, ring, tmp_path):
    s = client.put("/settings", json={"preset": "openai", "base_url": "https://api.openai.com/v1", "api_key": "sk-123"}).json()
    assert s["remote"] is True and s["api_key_set"] is True and "api_key" not in s
    assert ring.store == {("learnflex", "https://api.openai.com/v1"): "sk-123"}
    assert b"sk-123" not in (tmp_path / "learnflex.sqlite").read_bytes()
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


def test_llm_test_writes_model_list_and_prompt_when_tracing_enabled(app, client, monkeypatch):
    use_server(app, monkeypatch, fake_server(["llama3.1:latest"]))
    client.put("/settings", json={"llm_trace_enabled": True})
    result = client.post(
        "/llm/test",
        json={"base_url": "http://localhost:11434/v1", "model": "llama3.1:latest"},
    ).json()
    assert result["ok"] is True

    sink = client.app.state.llm_trace_sink
    sink.flush()
    records = [json.loads(line) for line in sink.path.read_text(encoding="utf-8").splitlines()]
    starts = [record for record in records if record["event"] == "request_started"]
    assert [(record["method"], record["path"]) for record in starts] == [
        ("GET", "models"),
        ("POST", "chat/completions"),
    ]
    assert starts[0]["request"] is None
    assert starts[1]["request"]["messages"][0]["content"] == 'Reply with {"ok": true}.'
    assert starts[0]["caller"] == "settings_test"


def test_missing_model_suggests_ollama_pull(app, client, monkeypatch):
    use_server(app, monkeypatch, fake_server(["llama3.1:latest"]))
    r = client.post("/llm/test", json={"base_url": "http://localhost:11434/v1", "model": "qwen3:8b"}).json()
    assert r["ok"] is False and r["hint"] == "ollama pull qwen3:8b"


def test_unreachable_server_is_reported_not_raised(client):
    r = client.post("/llm/test", json={"base_url": "http://127.0.0.1:9/v1"}).json()
    assert r["ok"] is False and "Can't reach" in r["error"]


def test_a_local_model_is_asked_to_skip_its_thinking(app, client, monkeypatch):
    """Left on, a reasoning model spends ~56 s thinking before eight short cards (DECISIONS.md)."""
    asked = []
    monkeypatch.setattr(app.state.settings, "client_class", lambda *a, **kw: asked.append(kw))

    client.put("/settings", json={"analysis_model": "m"})  # the default base URL is local
    app.state.settings.make_llm("analysis")
    client.put("/settings", json={"base_url": "https://api.openai.com/v1"})
    app.state.settings.make_llm("analysis")
    client.put("/settings", json={"reasoning": "off"})  # a remote provider can be asked too
    app.state.settings.make_llm("analysis")
    client.put("/settings", json={"base_url": "http://127.0.0.1:8080/v1", "reasoning": "on"})
    app.state.settings.make_llm("analysis")

    assert [kw["reasoning_off"] for kw in asked] == [True, False, True, False]


def test_the_connection_test_skips_thinking_on_a_local_provider(app, client, monkeypatch):
    """The ping is one line; a thinking model still spent 50 s on it in the trace."""
    asked = []

    def handle(request):
        if request.url.path.endswith("/models"):
            return httpx.Response(200, json={"data": [{"id": "m"}]})
        asked.append(json.loads(request.content))
        return httpx.Response(200, json={"choices": [{"message": {"content": '{"ok": true}'}}]})

    monkeypatch.setattr(app.state.settings, "client_class",
                        lambda *a, **kw: LLMClient(*a, transport=httpx.MockTransport(handle), **kw))
    assert client.post("/llm/test", json={"base_url": "http://127.0.0.1:8080/v1", "model": "m"}).json()["ok"]
    client.post("/llm/test", json={"base_url": "https://api.openai.com/v1", "model": "m"})

    assert [body.get("reasoning_effort") for body in asked] == ["none", None]


def test_the_reasoning_setting_takes_three_values(client):
    assert client.put("/settings", json={"reasoning": "maybe"}).status_code == 422
    assert client.put("/settings", json={"reasoning": "auto"}).status_code == 200
