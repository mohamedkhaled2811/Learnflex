from typing import Literal

from pydantic import BaseModel, Field

Level = Literal["A1", "A2", "B1", "B2", "C1", "C2"]


class TestConnection(BaseModel):
    base_url: str
    api_key: str | None = None  # None: use the key stored for this base URL
    model: str = ""


class UpdateProfile(BaseModel):
    name: str | None = None
    native_lang: str | None = None
    target_lang: str | None = None
    level: Level | None = None


class CreateProfile(BaseModel):
    name: str = Field(min_length=1)
    native_lang: str
    target_lang: str
    level: Level
    known_top_n: int = Field(0, ge=0, le=50_000)  # mark this many of the most common words known


class KnownWords(BaseModel):
    top_n: int = Field(0, ge=0, le=50_000)
    words: list[str] = Field(default_factory=list, max_length=100_000)  # a pasted list or a CSV's first column
