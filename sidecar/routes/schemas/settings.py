from typing import Literal

from pydantic import BaseModel


class TestConnection(BaseModel):
    base_url: str
    api_key: str | None = None  # None: use the key stored for this base URL
    model: str = ""


class UpdateProfile(BaseModel):
    name: str | None = None
    native_lang: str | None = None
    target_lang: str | None = None
    level: Literal["A1", "A2", "B1", "B2", "C1", "C2"] | None = None
