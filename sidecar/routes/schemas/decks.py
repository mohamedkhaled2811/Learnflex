from typing import Literal

from pydantic import BaseModel


class StartDeck(BaseModel):
    source_id: int


class SetWordStatus(BaseModel):
    lemma: str
    status: Literal["unknown", "learning", "known"]


class SingleCard(BaseModel):
    source_id: int
    cue_index: int
    term: str
    rejected: str | None = None  # a translation the learner did not understand
