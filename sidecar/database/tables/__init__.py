"""Every table, one class each. Import from here so all of them are registered on `Base.metadata`."""

from .base import Base
from .chat import ChatMessage
from .deck import Card, CardOccurrence, Deck, DeckChunk, DeckRareLemma, DeckWorker
from .media import Media
from .profile import Profile
from .setting import Setting
from .subtitle import Cue, SubtitleSource
from .vocabulary import VocabularyEntry
from .word_status import WordStatus

__all__ = [
    "Base", "Card", "CardOccurrence", "ChatMessage", "Cue", "Deck", "DeckChunk", "DeckRareLemma",
    "DeckWorker", "Media", "Profile", "Setting", "SubtitleSource", "VocabularyEntry", "WordStatus",
]
