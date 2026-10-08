"""Provider settings (SPEC › LLM provider layer). Values live in the `settings` table as JSON;
API keys live in the OS keychain, one per base URL, and never leave the sidecar."""

import json
import sqlite3
from urllib.parse import urlparse

import keyring
from keyring.errors import PasswordDeleteError

from llm import LLM

SERVICE = "learnflex"

DEFAULTS = {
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
    # Pre-watch analysis: keep lemmas rarer than this Zipf frequency for the level; at most this many per file.
    "zipf_thresholds": {"A1": 5.5, "A2": 5.0, "B1": 4.5, "B2": 4.0, "C1": 3.5, "C2": 3.0},
    "candidate_cap": 150,
    "pause_on_unknown": False,
    "whisper_model": "small",  # speech recognition: small, medium or large-v3  # player: pause at the start of a line with an unknown word
}

LOCAL_HOSTS = {"localhost", "127.0.0.1", "::1", "0.0.0.0"}


def load(conn: sqlite3.Connection) -> dict:
    stored = dict(conn.execute("SELECT key, value FROM settings").fetchall())
    return {k: json.loads(stored[k]) if k in stored else v for k, v in DEFAULTS.items()}


def save(conn: sqlite3.Connection, changes: dict):
    unknown = set(changes) - set(DEFAULTS)
    if unknown:
        raise ValueError(f"Unknown settings: {', '.join(sorted(unknown))}")
    conn.executemany(
        "INSERT INTO settings (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value",
        [(k, json.dumps(v)) for k, v in changes.items()],
    )


def is_remote(base_url: str) -> bool:
    """Anything not on this machine; settings must then say what text is sent there."""
    return (urlparse(base_url).hostname or "") not in LOCAL_HOSTS


def api_key(base_url: str) -> str:
    return keyring.get_password(SERVICE, base_url) or ""


def set_api_key(base_url: str, key: str):
    if key:
        keyring.set_password(SERVICE, base_url, key)
    else:
        try:
            keyring.delete_password(SERVICE, base_url)
        except PasswordDeleteError:
            pass


def _mode_key(base_url: str, model: str) -> str:
    return f"llm_mode:{base_url}|{model}"


def save_mode(conn: sqlite3.Connection, base_url: str, model: str, mode: str):
    """The JSON mode Test connection found to work for this server and model."""
    conn.execute(
        "INSERT INTO settings (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value",
        (_mode_key(base_url, model), json.dumps(mode)),
    )


def make_llm(conn: sqlite3.Connection, purpose: str) -> LLM:
    """A client for 'analysis' or 'chat' from the saved settings, key and detected JSON mode."""
    s = load(conn)
    model = (s["chat_model"] if purpose == "chat" else "") or s["analysis_model"]
    if not model:
        raise ValueError("No model chosen yet. Pick one in Settings.")
    row = conn.execute("SELECT value FROM settings WHERE key = ?", (_mode_key(s["base_url"], model),)).fetchone()
    return LLM(
        s["base_url"],
        model,
        api_key=api_key(s["base_url"]),
        temperature=s[f"temperature_{purpose}"],
        timeout=s[f"timeout_{purpose}"],
        mode=json.loads(row[0]) if row else "json_schema",
    )
