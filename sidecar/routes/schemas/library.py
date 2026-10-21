from pydantic import BaseModel, Field


class AddFolder(BaseModel):
    path: str = Field(min_length=1)
