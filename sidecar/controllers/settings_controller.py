"""Provider and app settings (SPEC › LLM provider layer), and building LLM clients from them."""

from urllib.parse import urlparse

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import Invalid, NotReady
from llm_trace import LLMTraceSink, NULL_LLM_TRACE_SINK
from repositories import SettingsRepository
from services.api_keys import get_api_key, set_api_key
from services.llm import LLMClient, LLMError

DEFAULT_SETTINGS = {
    "preset": "ollama",
    "base_url": "http://localhost:11434/v1",
    "analysis_model": "",
    "chat_model": "",  # empty: same as analysis
    "temperature_analysis": 0.2,
    "temperature_chat": 0.5,
    "context_length": 8192,
    "max_parallel_local": 1,
    "max_parallel_remote": 4,
    "timeout_analysis": 120,
    "timeout_chat": 60,
    # Skip a reasoning model's thinking: the difference between a 5 s and a 60 s call on a local
    # provider. "auto" asks a local provider only, "on" leaves the model alone, "off" asks any provider.
    "reasoning": "auto",
    # Word picking: keep lemmas rarer than this Zipf frequency for the level, at most this many per film.
    "zipf_thresholds": {"A1": 5.5, "A2": 5.0, "B1": 4.5, "B2": 4.0, "C1": 3.5, "C2": 3.0},
    "candidate_cap": 150,
    "pause_on_unknown": False,  # player: pause at the start of a line with an unknown word
    "whisper_model": "small",  # speech recognition: small, medium or large-v3
    "llm_trace_enabled": False,  # opt-in local trace of every LLM request, off on first run
}

LOCAL_HOSTS = {"localhost", "127.0.0.1", "::1", "0.0.0.0"}
PING_SCHEMA = {"type": "object", "required": ["ok"], "properties": {"ok": {"type": "boolean"}}}
REASONING_CHOICES = ("auto", "on", "off")


def is_remote(base_url: str) -> bool:
    """Anything not on this machine; Settings then tells the learner what text is sent there."""
    return (urlparse(base_url).hostname or "") not in LOCAL_HOSTS


def _json_mode_key(base_url: str, model: str) -> str:
    return f"llm_mode:{base_url}|{model}"


class SettingsController:
    def __init__(self, sessions: sessionmaker[Session], client_class=LLMClient,
                 trace_sink: LLMTraceSink | None = None, instance_id: str = ""):
        self.sessions = sessions
        self.client_class = client_class  # tests swap in a client with a fake transport
        self.trace_sink = trace_sink or NULL_LLM_TRACE_SINK
        self.instance_id = instance_id

    def load(self) -> dict:
        """Every setting: saved value or default."""
        with self.sessions.begin() as s:
            saved = SettingsRepository(s).all()
        return {k: saved.get(k, v) for k, v in DEFAULT_SETTINGS.items()}

    def view(self) -> dict:
        """Settings for the app. The API key itself is never included; the trace file path is."""
        settings = self.load()
        path = self.trace_sink.path
        return {**settings, "api_key_set": bool(get_api_key(settings["base_url"])),
                "remote": is_remote(settings["base_url"]),
                "llm_trace_log_path": str(path) if path else None}

    def update(self, changes: dict, api_key: str | None = None) -> dict:
        """Partial update. `api_key` is stored for the (new) base URL; "" removes it."""
        unknown = set(changes) - set(DEFAULT_SETTINGS)
        if unknown:
            raise Invalid(f"Unknown settings: {', '.join(sorted(unknown))}")
        if "llm_trace_enabled" in changes and not isinstance(changes["llm_trace_enabled"], bool):
            raise Invalid("llm_trace_enabled must be a boolean")
        if "reasoning" in changes and changes["reasoning"] not in REASONING_CHOICES:
            raise Invalid(f"reasoning must be one of: {', '.join(REASONING_CHOICES)}")
        with self.sessions.begin() as s:
            SettingsRepository(s).put(changes)
        if api_key is not None:
            set_api_key(self.load()["base_url"], api_key)
        if "llm_trace_enabled" in changes:
            self.trace_sink.set_enabled(changes["llm_trace_enabled"])
        return self.view()

    def make_llm(self, purpose: str, caller: str | None = None, **extra) -> LLMClient:
        """A client for "analysis" or "chat" from the saved settings, key and detected JSON mode.

        `caller`/`extra` are the trace's correlation fields for this client's requests
        (for example `word_card` with its source and cue, or `analysis_batch` with its deck).
        """
        settings = self.load()
        model = (settings["chat_model"] if purpose == "chat" else "") or settings["analysis_model"]
        if not model:
            raise NotReady("No model chosen yet. Pick one in Settings.")
        with self.sessions.begin() as s:
            mode = SettingsRepository(s).get(_json_mode_key(settings["base_url"], model), "json_schema")
        context = {"instance_id": self.instance_id, "caller": caller or purpose, **extra}
        reasoning_off = settings["reasoning"] == "off" or (
            settings["reasoning"] == "auto" and not is_remote(settings["base_url"]))
        return self.client_class(settings["base_url"], model, api_key=get_api_key(settings["base_url"]),
                                 temperature=settings[f"temperature_{purpose}"],
                                 timeout=settings[f"timeout_{purpose}"], mode=mode,
                                 reasoning_off=reasoning_off,
                                 trace_sink=self.trace_sink, context=context)

    async def test_connection(self, base_url: str, api_key: str | None, model: str) -> dict:
        """The server's models; with a model, also the JSON mode it supports, which is saved for later."""
        key = get_api_key(base_url) if api_key is None else api_key
        llm = self.client_class(base_url, model, api_key=key, timeout=60, trace_sink=self.trace_sink,
                                # A local reasoning model thinks before this one-line ping too: 50 s in the trace.
                                reasoning_off=not is_remote(base_url),
                                context={"instance_id": self.instance_id, "caller": "settings_test"})
        try:
            models = await llm.models(caller="settings_test")
            if not model:
                return {"ok": True, "models": models}
            if model not in models:
                return {"ok": False, "models": models, "error": f"{model} isn't available on this server.",
                        "hint": f"ollama pull {model}" if ":11434" in base_url else None}
            await llm.json([{"role": "user", "content": 'Reply with {"ok": true}.'}], PING_SCHEMA, "ping")
            with self.sessions.begin() as s:
                SettingsRepository(s).put({_json_mode_key(base_url, model): llm.mode})
            return {"ok": True, "models": models, "mode": llm.mode}
        except LLMError as e:
            return {"ok": False, "error": str(e)}
        finally:
            await llm.aclose()
