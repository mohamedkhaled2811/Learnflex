"""API keys live in the OS keychain, one per base URL, and never leave the sidecar."""

import keyring
from keyring.errors import PasswordDeleteError

SERVICE = "learnflex"


def get_api_key(base_url: str) -> str:
    return keyring.get_password(SERVICE, base_url) or ""


def set_api_key(base_url: str, key: str):
    """An empty key removes the stored one."""
    if key:
        keyring.set_password(SERVICE, base_url, key)
    else:
        try:
            keyring.delete_password(SERVICE, base_url)
        except PasswordDeleteError:
            pass
