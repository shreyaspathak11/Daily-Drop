from pydantic import BaseModel, Field


class GameRound(BaseModel):
    id: str = Field(..., min_length=1, max_length=24)
    claim: str = Field(..., min_length=12, max_length=140)
    is_real: bool
    explanation: str = Field(..., min_length=12, max_length=220)
    drop_id: str | None = None
    source_tag: str = Field(default="TECH", max_length=24)


class DailyGamePayload(BaseModel):
    title: str = "Catch the Drop"
    rounds: list[GameRound] = Field(default_factory=list)


class DailyGameResponse(BaseModel):
    edition_date: str
    title: str = "Catch the Drop"
    drop_ids: list[str] = Field(default_factory=list)
    rounds: list[GameRound] = Field(default_factory=list)
    provider_used: str = "groq"
    cached: bool = False
