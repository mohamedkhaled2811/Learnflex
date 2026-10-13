from fastapi import APIRouter, Body, Request

from routes.schemas.settings import CreateProfile, KnownWords, TestConnection, UpdateProfile

router = APIRouter()


@router.get("/settings")
def get_settings(request: Request):
    return request.app.state.settings.view()


@router.put("/settings")
def update_settings(request: Request, body: dict = Body(...)):
    """Partial update. `api_key` goes to the OS keychain for the (new) base URL; "" removes it."""
    api_key = body.pop("api_key", None)
    return request.app.state.settings.update(body, api_key)


@router.post("/llm/test")
async def test_connection(body: TestConnection, request: Request):
    """The server's models; with a model, also the JSON mode it supports (saved for later)."""
    return await request.app.state.settings.test_connection(body.base_url, body.api_key, body.model)


@router.get("/profiles/active")
def active_profile(request: Request):
    return request.app.state.profiles.active()


@router.put("/profiles/active")
def update_active_profile(body: UpdateProfile, request: Request):
    return request.app.state.profiles.update_active(body.model_dump(exclude_none=True))


@router.get("/profiles")
def list_profiles(request: Request):
    return request.app.state.profiles.profiles()


@router.post("/profiles")
def create_profile(body: CreateProfile, request: Request):
    """The new profile becomes the active one."""
    return request.app.state.profiles.create(body.model_dump(exclude={"known_top_n"}), body.known_top_n)


@router.post("/profiles/{profile_id}/activate")
def activate_profile(profile_id: int, request: Request):
    """The app closes the open file first, so no deck keeps building for the previous learner."""
    return request.app.state.profiles.activate(profile_id)


@router.post("/profiles/active/known-words")
def add_known_words(body: KnownWords, request: Request):
    return request.app.state.profiles.add_known_words(body.top_n, body.words)
