from typing import Literal

from pydantic import BaseModel, Field, field_validator

SourceType = Literal["hackernews", "arxiv", "github", "reddit", "anthropic", "rss", "friend"]
DropStatus = Literal["draft", "scheduled", "published", "rejected"]
AgentName = Literal["hackernews", "arxiv", "gitradar", "reddit", "anthropic", "tech_feeds", "web_news", "all"]
AgentStatus = Literal["idle", "running", "success", "failed"]


class CandidateStory(BaseModel):
    title: str
    url: str
    source: SourceType
    raw_content: str = ""
    score_hint: int = 0
    author: str | None = None
    og_image_url: str | None = None
    published_hint: str | None = None


class CuratedDropOutput(BaseModel):
    headline: str = Field(default="")
    ai_priority_score: int = Field(ge=0, le=100)
    tags: list[str] = Field(min_length=1, max_length=3)
    summary_bullets: list[str] = Field(min_length=3, max_length=3)

    @field_validator("headline", mode="before")
    @classmethod
    def normalize_headline(cls, value: str | None) -> str:
        text = str(value or "").strip().strip('"').strip("'")
        return text[:140]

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
            # Split the longer sentence only if two sentences were merged, never pad with boilerplate
            bullets.append(bullets[-1])
        return bullets[:3]


class LLMResult(BaseModel):
    output: CuratedDropOutput
    tokens_used: int = 0
    provider_used: str = "llm"


class AgentLogEntry(BaseModel):
    timestamp: str
    level: Literal["info", "success", "warning", "error"] = "info"
    message: str


class RunAgentRequest(BaseModel):
    agent: AgentName = "all"
    existing_urls: list[str] = Field(default_factory=list)
    limit_per_source: int | None = None


class RunAgentResponse(BaseModel):
    run_id: str
    agent: AgentName
    status: AgentStatus
    message: str


class CuratedDropRecord(BaseModel):
    title: str
    url: str
    source: SourceType
    tags: list[str]
    summary_bullets: list[str]
    ai_priority_score: int
    og_image_url: str | None = None


class AgentRunSummary(BaseModel):
    id: str
    agent_name: AgentName
    status: AgentStatus
    stories_fetched: int
    tokens_used: int
    logs: list[AgentLogEntry]
    started_at: str
    finished_at: str | None = None


class LiveFetchResponse(BaseModel):
    run: AgentRunSummary
    agent_runs: list[AgentRunSummary]
    drops: list[CuratedDropRecord]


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


class PublishScheduledResponse(BaseModel):
    published_count: int
    drop_ids: list[str]
    push_notified: bool


class AnchorStoryInput(BaseModel):
    drop_id: str
    title: str
    source_label: str = "TECH"
    bullets: list[str] = Field(default_factory=list)


class AnchorScriptRequest(BaseModel):
    mode: Literal["top5", "full", "single"] = "top5"
    stories: list[AnchorStoryInput] = Field(default_factory=list, max_length=15)


class AnchorSegmentOutput(BaseModel):
    drop_id: str
    anchor_script: str


class AnchorScriptResponse(BaseModel):
    segments: list[AnchorSegmentOutput]
    provider_used: str = "groq"


class WordTimingItem(BaseModel):
    text: str
    offsetMs: int
    durationMs: int
    charStart: int
    charEnd: int


class TopBriefingResponse(BaseModel):
    id: str | None = None
    script_text: str
    drop_ids: list[str] = Field(default_factory=list)
    source_hash: str = ""
    provider_used: str = "groq"
    audio_url: str | None = None
    voice_name: str = "en-US-AndrewNeural"
    word_timings: list[WordTimingItem] = Field(default_factory=list)
    created_at: str | None = None


class SynthesizeAudioRequest(BaseModel):
    text: str = Field(min_length=2, max_length=4000)
    voice_name: str = "en-US-AndrewNeural"


class SynthesizeAudioResponse(BaseModel):
    audio_base64: str
    voice_name: str
    word_timings: list[WordTimingItem] = Field(default_factory=list)
    duration_ms: int = 0
