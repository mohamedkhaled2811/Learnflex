from fastapi import APIRouter, Request

from routes.schemas.decks import SetWordStatus, SingleCard, StartDeck

router = APIRouter()


@router.post("/decks/start")
async def start_deck(body: StartDeck, request: Request):
    return await request.app.state.decks.start(body.source_id)


@router.get("/decks/{deck_id}/cards")
def deck_cards(deck_id: int, request: Request):
    return request.app.state.decks.cards(deck_id)


@router.get("/decks/{deck_id}/events")
def deck_events(deck_id: int, request: Request):
    """Cards saved before connecting come from `GET /decks/{id}/cards`."""
    return request.app.state.decks.events(deck_id)


@router.post("/decks/{deck_id}/translate")
async def translate_deck(deck_id: int, request: Request):
    """The quiz is over: translate the cards marked unknown. Events come on `/decks/{id}/events` again."""
    return await request.app.state.decks.translate(deck_id)


@router.post("/decks/{deck_id}/cancel")
def cancel_deck(deck_id: int, request: Request):
    request.app.state.decks.cancel(deck_id)
    return {"ok": True}


@router.post("/cards/single")
async def single_card(body: SingleCard, request: Request):
    return await request.app.state.cards.card_for(body.source_id, body.cue_index, body.term, body.rejected)


@router.post("/words/status")
def set_word_status(body: SetWordStatus, request: Request):
    request.app.state.profiles.set_word_status(body.lemma, body.status)
    return {"ok": True}
