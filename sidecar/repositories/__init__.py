"""Every database query lives here, one class per area. Each class is built with a SQLAlchemy Session."""

from .chat_repository import ChatRepository
from .deck_repository import DeckRepository
from .media_repository import MediaRepository
from .profile_repository import ProfileRepository
from .settings_repository import SettingsRepository
from .subtitle_repository import SubtitleRepository
from .vocabulary_repository import VocabularyRepository
from .word_status_repository import WordStatusRepository

__all__ = ["ChatRepository", "DeckRepository", "MediaRepository", "ProfileRepository", "SettingsRepository",
           "SubtitleRepository", "VocabularyRepository", "WordStatusRepository"]
