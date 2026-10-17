from typing import Literal

from fastapi import APIRouter, Query, Request

from routes.schemas.vocabulary import Export, Grade, Kind, SaveWord, UpdateNotes

router = APIRouter()


@router.post("/vocabulary")
def save_word(body: SaveWord, request: Request):
    return request.app.state.vocabulary.save(body.source_id, body.cue_index, body.card.model_dump())


@router.get("/vocabulary")
def list_vocabulary(request: Request, q: str = "", status: Literal["unknown", "learning", "known"] | None = None,
                    kind: Kind | None = None, media_id: str | None = None, since: int | None = None,
                    sort: Literal["newest", "oldest", "az", "due"] = "newest",
                    limit: int = Query(50, ge=1, le=500), offset: int = Query(0, ge=0)):
    return request.app.state.vocabulary.search(q=q, status=status, kind=kind, media_id=media_id, since=since,
                                             sort=sort, limit=limit, offset=offset)


@router.get("/vocabulary/films")
def vocabulary_films(request: Request):
    return {"films": request.app.state.vocabulary.films()}


@router.patch("/vocabulary/{entry_id}")
def update_notes(entry_id: int, body: UpdateNotes, request: Request):
    return request.app.state.vocabulary.update_notes(entry_id, body.notes)


@router.delete("/vocabulary/{entry_id}")
def delete_word(entry_id: int, request: Request):
    request.app.state.vocabulary.delete(entry_id)
    return {"ok": True}


@router.post("/vocabulary/export")
def export_vocabulary(body: Export, request: Request):
    """Writes the file or notes and says how many words went in."""
    return request.app.state.vocabulary.export(body.format, body.path, body.media_id)


@router.get("/review/due")
def due_words(request: Request, limit: int = Query(20, ge=1, le=200)):
    return request.app.state.review.due(limit)


@router.get("/review/media/{media_id}")
def media_words(media_id: str, request: Request, limit: int = Query(200, ge=1, le=500)):
    return request.app.state.review.media(media_id, limit)


@router.post("/review/{entry_id}")
def grade_word(entry_id: int, body: Grade, request: Request):
    return request.app.state.review.grade(entry_id, body.rating)


@router.get("/review/{entry_id}/preview")
def preview_grades(entry_id: int, request: Request):
    return request.app.state.review.preview(entry_id)
