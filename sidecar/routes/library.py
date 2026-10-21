from fastapi import APIRouter, Request

from routes.schemas.library import AddFolder

router = APIRouter()


@router.get("/library")
def library(request: Request):
    """Every video under the added folders, the folders themselves, and the video to resume.

    The folders are rescanned on every call, so files added while the app was closed appear."""
    return request.app.state.library.library()


@router.post("/library/folders")
def add_folder(body: AddFolder, request: Request):
    """Adds a folder of videos to the library, its subfolders included, and answers the library it makes."""
    return request.app.state.library.add_folder(body.path)


@router.delete("/library/folders")
def remove_folder(path: str, request: Request):
    """Stops reading a folder and answers the library that is left."""
    return request.app.state.library.remove_folder(path)
