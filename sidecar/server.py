"""Builds the FastAPI app: the database, the controllers, the routes, and the token check."""

import secrets
from pathlib import Path

from fastapi import Depends, FastAPI, Header, HTTPException, Request
from fastapi.responses import JSONResponse

from controllers import (
    CardController, DeckController, Invalid, LibraryController, MediaController, NotFound, NotReady, ProfileController,
    ReviewController, SettingsController, SubtitleController, TranscriptionController, TutorController,
    VocabularyController,
)
from database.engine import make_engine, make_sessions
from database.migrate import upgrade
from routes import decks, health, library, media, settings, subtitles, tutor, vocabulary
from services.llm import LLMError

ERROR_STATUS = {NotFound: 404, NotReady: 409, Invalid: 422, LLMError: 502}


def create_app(token: str, database_url: str, data_dir: Path) -> FastAPI:
    """Every request must send `Authorization: Bearer <token>`. Migrates the database first."""
    expected = f"Bearer {token}".encode()

    def check_token(authorization: str = Header("")):
        if not secrets.compare_digest(authorization.encode(), expected):
            raise HTTPException(401, "Missing or wrong token")

    engine = make_engine(database_url)
    upgrade(engine)
    sessions = make_sessions(engine)

    app = FastAPI(dependencies=[Depends(check_token)])
    state = app.state
    state.settings = SettingsController(sessions)
    state.profiles = ProfileController(sessions)
    state.media = MediaController(sessions)
    state.subtitles = SubtitleController(sessions)
    state.decks = DeckController(sessions, state.settings, state.profiles)
    state.cards = CardController(sessions, state.settings, state.profiles)
    state.tutor = TutorController(sessions, state.settings, state.profiles)
    state.vocabulary = VocabularyController(sessions)
    state.review = ReviewController(sessions)
    state.library = LibraryController(sessions, state.settings, state.profiles, data_dir / "thumbnails")
    state.transcriptions = TranscriptionController(sessions, data_dir / "whisper", state.settings, state.profiles)

    for error, status in ERROR_STATUS.items():
        app.add_exception_handler(error, _responder(status))
    for module in (health, library, media, subtitles, decks, tutor, settings, vocabulary):
        app.include_router(module.router)
    return app


def _responder(status: int):
    async def respond(request: Request, error: Exception):
        return JSONResponse({"detail": str(error)}, status_code=status)
    return respond
