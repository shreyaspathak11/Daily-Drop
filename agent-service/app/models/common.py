from typing import Literal

SourceType = Literal["hackernews", "arxiv", "github", "reddit", "anthropic", "rss", "friend"]
DropStatus = Literal["draft", "scheduled", "published", "rejected"]
AgentName = Literal[
    "hackernews",
    "arxiv",
    "gitradar",
    "reddit",
    "anthropic",
    "tech_feeds",
    "web_news",
    "all",
]
AgentStatus = Literal["idle", "running", "success", "failed"]
LogLevel = Literal["info", "success", "warning", "error"]
