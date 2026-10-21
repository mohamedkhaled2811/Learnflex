"""Provider and app settings (SPEC › LLM provider layer), and building LLM clients from them."""

from urllib.parse import urlparse

from sqlalchemy.orm import Session, sessionmaker

from controllers.errors import Invalid, NotReady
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
    # Word picking: keep lemmas rarer than this Zipf frequency for the level, at most this many per film.
    "zipf_thresholds": {"A1": 4.5, "A2": 4.0, "B1": 3.5, "B2": 3.0, "C1": 2.5, "C2": 2.0},
    "candidate_cap": 150,
    "pause_on_unknown": False,  # player: pause at the start of a line with an unknown word
    "whisper_model": "small",  # speech recognition: small, medium or large-v3
    "ui_language": "en",  # the language the interface is drawn in; a learner's own languages are on the profile
    "media_folders": [],  # the folders the library reads videos from, and their subfolders
}

LOCAL_HOSTS = {"localhost", "127.0.0.1", "::1", "0.0.0.0"}
PING_SCHEMA = {"type": "object", "required": ["ok"], "properties": {"ok": {"type": "boolean"}}}


def is_remote(base_url: str) -> bool:
    """Anything not on this machine; Settings then tells the learner what text is sent there."""
    return (urlparse(base_url).hostname or "") not in LOCAL_HOSTS


def _json_mode_key(base_url: str, model: str) -> str:
    return f"llm_mode:{base_url}|{model}"


class SettingsController:
    def __init__(self, sessions: sessionmaker[Session], client_class=LLMClient):
        self.sessions = sessions
        self.client_class = client_class  # tests swap in a client with a fake transport

    def load(self) -> dict:
        """Every setting: saved value or default."""
        with self.sessions.begin() as s:
            saved = SettingsRepository(s).all()
        return {k: saved.get(k, v) for k, v in DEFAULT_SETTINGS.items()}

    def view(self) -> dict:
        """Settings for the app. The API key itself is never included."""
        settings = self.load()
        return {**settings, "api_key_set": bool(get_api_key(settings["base_url"])),
                "remote": is_remote(settings["base_url"])}

    def update(self, changes: dict, api_key: str | None = None) -> dict:
        """Partial update. `api_key` is stored for the (new) base URL; "" removes it."""
        unknown = set(changes) - set(DEFAULT_SETTINGS)
        if unknown:
            raise Invalid(f"Unknown settings: {', '.join(sorted(unknown))}")
        folders = changes.get("media_folders")
        if "media_folders" in changes and (not isinstance(folders, list) or not all(isinstance(p, str) for p in folders)):
            raise Invalid("media_folders must be a list of folder paths")
        with self.sessions.begin() as s:
            SettingsRepository(s).put(changes)
        if api_key is not None:
            set_api_key(self.load()["base_url"], api_key)
        return self.view()

    def make_llm(self, purpose: str) -> LLMClient:
        """A client for "analysis" or "chat" from the saved settings, key and detected JSON mode."""
        settings = self.load()
        model = (settings["chat_model"] if purpose == "chat" else "") or settings["analysis_model"]
        if not model:
            raise NotReady("No model chosen yet. Pick one in Settings.")
        with self.sessions.begin() as s:
            mode = SettingsRepository(s).get(_json_mode_key(settings["base_url"], model), "json_schema")
        return self.client_class(settings["base_url"], model, api_key=get_api_key(settings["base_url"]),
                                 temperature=settings[f"temperature_{purpose}"],
                                 timeout=settings[f"timeout_{purpose}"], mode=mode)

    async def test_connection(self, base_url: str, api_key: str | None, model: str) -> dict:
        """The server's models; with a model, also the JSON mode it supports, which is saved for later."""
        key = get_api_key(base_url) if api_key is None else api_key
        llm = self.client_class(base_url, model, api_key=key, timeout=60)
        try:
            models = await llm.models()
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
