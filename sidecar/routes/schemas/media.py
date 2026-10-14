from pydantic import BaseModel


class OpenMedia(BaseModel):
    path: str


class SavePosition(BaseModel):
    position_ms: int
    finished: bool = False  # played to the end: the library marks it watched


class SaveOffset(BaseModel):
    offset_ms: int
