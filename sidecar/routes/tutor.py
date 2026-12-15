from fastapi import APIRouter, Request
from fastapi.responses import StreamingResponse

from routes.schemas.tutor import AskTutor

router = APIRouter()


@router.post("/chat")
def ask_tutor(body: AskTutor, request: Request):
    """Streams the answer as SSE `{"delta"}` events, then `{"done"}` or `{"error"}`."""
    events = request.app.state.tutor.ask(body.media_id, body.source_id, body.position_ms, body.question,
                                         body.selection, [cue.model_dump() for cue in body.context_cues])
    return StreamingResponse(events, media_type="text/event-stream")
