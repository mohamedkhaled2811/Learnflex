from pydantic import BaseModel


class OpenMedia(BaseModel):
    path: str


class SavePosition(BaseModel):
    position_ms: int


class SaveOffset(BaseModel):
    offset_ms: int
