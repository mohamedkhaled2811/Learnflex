from pathlib import Path

from fastapi import APIRouter, Request

from routes.schemas.media import OpenMedia, SaveOffset, SavePosition

router = APIRouter(prefix="/media")


@router.post("/open")
def open_media(body: OpenMedia, request: Request):
    return request.app.state.media.open(Path(body.path))


@router.post("/probe")
def probe_media(body: OpenMedia, request: Request):
    return request.app.state.media.probe(Path(body.path))


@router.put("/{media_id}/position")
def save_position(media_id: str, body: SavePosition, request: Request):
    fields = {"watched": True} if body.finished else {}
    request.app.state.media.update(media_id, last_position_ms=body.position_ms, **fields)
    return {"ok": True}


@router.put("/{media_id}/offset")
def save_offset(media_id: str, body: SaveOffset, request: Request):
    """Subtitle sync offset; cue times themselves are never rewritten."""
    request.app.state.media.update(media_id, subtitle_offset_ms=body.offset_ms)
    return {"ok": True}
