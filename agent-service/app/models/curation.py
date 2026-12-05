from pydantic import BaseModel, Field, field_validator

from app.models.common import SourceType


class CuratedDropOutput(BaseModel):
    headline: str = Field(default="")
    ai_priority_score: int = Field(ge=0, le=100)
    tags: list[str] = Field(min_length=1, max_length=3)
    summary_bullets: list[str] = Field(min_length=3, max_length=3)

    @field_validator("headline", mode="before")
    @classmethod
    def normalize_headline(cls, value: str | None) -> str:
        return str(value or "").strip().strip('"').strip("'")[:140]

    @field_validator("tags", mode="before")
    @classmethod
    def normalize_tags(cls, value: list[str]) -> list[str]:
        cleaned: list[str] = []
        for raw in value[:3]:
            tag = str(raw).strip().lstrip("#").upper()
            if tag and tag not in cleaned:
                cleaned.append(tag[:20])
        return cleaned or ["TECH"]

    @field_validator("summary_bullets", mode="before")
    @classmethod
    def normalize_bullets(cls, value: list[str]) -> list[str]:
        bullets = [str(item).strip() for item in value if str(item).strip()]
        if len(bullets) < 2:
            raise ValueError("Summary must contain at least 2 real sentences.")
        if len(bullets) == 2:
            bullets.append(bullets[-1])
        return bullets[:3]


class LLMResult(BaseModel):
    output: CuratedDropOutput
    tokens_used: int = 0
    provider_used: str = "groq"


class SummarizeUrlRequest(BaseModel):
    url: str
    title: str | None = None
    squad_note: str | None = None


class SummarizeUrlResponse(BaseModel):
    title: str
    url: str
    ai_priority_score: int
    tags: list[str]
    summary_bullets: list[str]
    tokens_used: int
    og_image_url: str | None = None


class RewriteDropRequest(BaseModel):
    url: str
    title: str
    source: SourceType = "rss"
    existing_bullets: list[str] = Field(default_factory=list)


class RewriteDropResponse(BaseModel):
    title: str
    ai_priority_score: int
    tags: list[str]
    summary_bullets: list[str]
    tokens_used: int
    provider_used: str
    og_image_url: str | None = None
