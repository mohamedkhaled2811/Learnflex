"""Builds the FastAPI app: the database, the controllers, the routes, and the token check."""

import os
import secrets
import uuid
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import Depends, FastAPI, Header, HTTPException, Request
from fastapi.responses import JSONResponse

from controllers import (
    CardController, DeckController, Invalid, MediaController, NotFound, NotReady, ProfileController,
    SettingsController, SubtitleController, TranscriptionController, TutorController,
)
from database.engine import make_engine, make_sessions
from database.migrate import upgrade
from llm_trace import JsonlLLMTraceSink
from routes import decks, health, media, settings, subtitles, tutor
from services.llm import LLMError, TurnGate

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

    # One id per sidecar process, so traces and a leftover process can be told apart.
    instance_id = str(uuid.uuid4())
    state_settings = SettingsController(sessions, instance_id=instance_id)
    trace_sink = JsonlLLMTraceSink(
        data_dir / "logs" / "llm-trace.log",
        enabled=state_settings.load()["llm_trace_enabled"],
    )
    state_settings.trace_sink = trace_sink

    @asynccontextmanager
    async def lifespan(_app):
        try:
            yield
        finally:
            trace_sink.close()

    app = FastAPI(dependencies=[Depends(check_token)], lifespan=lifespan)
    state = app.state
    state.instance_id = instance_id
    state.pid = os.getpid()
    state.llm_trace_sink = trace_sink
    state.settings = state_settings
    state.profiles = ProfileController(sessions)
    state.media = MediaController(sessions)
    state.subtitles = SubtitleController(sessions)
    # One gate for the whole app: a clicked word or a chat answer goes ahead of the deck's batches.
    state.turns = TurnGate()
    state.decks = DeckController(sessions, state.settings, state.profiles, instance_id=instance_id,
                                 turns=state.turns)
    state.cards = CardController(sessions, state.settings, state.profiles, turns=state.turns)
    state.tutor = TutorController(sessions, state.settings, state.profiles, turns=state.turns)
    state.transcriptions = TranscriptionController(sessions, data_dir / "whisper", state.settings, state.profiles)

    for error, status in ERROR_STATUS.items():
        app.add_exception_handler(error, _responder(status))
    for module in (health, media, subtitles, decks, tutor, settings):
        app.include_router(module.router)
    return app


def _responder(status: int):
    async def respond(request: Request, error: Exception):
        return JSONResponse({"detail": str(error)}, status_code=status)
    return respond
