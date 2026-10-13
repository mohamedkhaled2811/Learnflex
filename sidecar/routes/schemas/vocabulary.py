from typing import Literal

from pydantic import AliasChoices, BaseModel, Field

Kind = Literal["word", "phrasal_verb", "idiom", "slang", "expression"]


class SavedCard(BaseModel):
    """The card text the app shows; the sidecar takes the line, timing and file from the subtitle source."""
    term: str = Field(min_length=1)
    lemma: str | None = None  # cards from a deck have one; a card for a clicked word may not
    kind: Kind = Field("word", validation_alias=AliasChoices("kind", "type"))  # deck cards call it `type`
    translation: str
    explanation: str = ""
    ipa: str | None = None


class SaveWord(BaseModel):
    source_id: int
    cue_index: int
    card: SavedCard


class UpdateNotes(BaseModel):
    notes: str | None


class Export(BaseModel):
    format: Literal["csv", "obsidian"]
    path: str  # a .csv file, or the folder for the Obsidian notes
    media_id: str | None = None  # one film; None exports everything


class Grade(BaseModel):
    rating: Literal["again", "hard", "good", "easy"]
