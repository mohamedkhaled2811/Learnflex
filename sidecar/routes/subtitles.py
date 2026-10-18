from fastapi import APIRouter, Request

from routes.schemas.subtitles import LoadSubtitles, StartTranscription

router = APIRouter()


@router.post("/subtitles/load")
def load_subtitles(body: LoadSubtitles, request: Request):
    return request.app.state.subtitles.load(body.media_id, body.kind, body.locator, body.codec, body.lang,
                                            body.since)


@router.post("/transcribe")
async def start_transcription(body: StartTranscription, request: Request):
    """Async: the job is started on the event loop."""
    return request.app.state.transcriptions.start(body.media_id)


@router.get("/transcribe/{media_id}/events")
def transcription_events(media_id: str, request: Request):
    """SSE: progress (`step` download or recognize, `progress`, `seconds_left`), then a final `status`
    event; `done` carries the new `source`."""
    return request.app.state.transcriptions.events(media_id)


@router.post("/transcribe/{media_id}/cancel")
def cancel_transcription(media_id: str, request: Request):
    request.app.state.transcriptions.cancel(media_id)
    return {"ok": True}
