from pydantic import BaseModel, Field

from app.models.common import AgentName, AgentStatus, LogLevel, SourceType


class CandidateStory(BaseModel):
    title: str
    url: str
    source: SourceType
    raw_content: str = ""
    score_hint: int = 0
    author: str | None = None
    og_image_url: str | None = None
    published_hint: str | None = None


class AgentLogEntry(BaseModel):
    timestamp: str
    level: LogLevel = "info"
    message: str


class RunAgentRequest(BaseModel):
    agent: AgentName = "all"
    existing_urls: list[str] = Field(default_factory=list)
    limit_per_source: int | None = None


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
