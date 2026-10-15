from fastapi import APIRouter, Request

router = APIRouter()


@router.get("/library")
def library(request: Request, path: str | None = None):
    """The folder at `path`, or the one shown last ({"path": null} when none). Showing a folder remembers it."""
    return request.app.state.library.folder(path)
