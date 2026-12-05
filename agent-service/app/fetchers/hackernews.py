import asyncio
import re

import httpx

from app.fetchers.html_scraper import enrich_story_from_url
from app.models.schemas import CandidateStory

HN_BASE_URL = "https://hacker-news.firebaseio.com/v0"

TECH_KEYWORDS = (
    "ai",
    "llm",
    "gpt",
    "claude",
    "gemini",
    "llama",
    "deepseek",
    "openai",
    "anthropic",
    "agent",
    "machine learning",
    "neural",
    "transformer",
    "inference",
    "vllm",
    "cuda",
    "gpu",
    "compiler",
    "rust",
    "python",
    "typescript",
    "javascript",
    "next.js",
    "react",
    "postgres",
    "sqlite",
    "database",
    "kubernetes",
    "docker",
    "linux",
    "wasm",
    "webassembly",
    "devtools",
    "github",
    "git",
    "open source",
    "distributed",
    "systems",
    "kernel",
    "api",
    "benchmark",
    "vector",
    "cloud",
    "model",
    "code",
    "programming",
    "developer",
    "software",
    "web",
    "security",
    "browser",
)

KEYWORD_PATTERN = re.compile(
    r"\b(?:" + "|".join(re.escape(kw) for kw in TECH_KEYWORDS) + r")\b",
    flags=re.IGNORECASE,
)


def matches_tech_keywords(title: str) -> bool:
    return bool(KEYWORD_PATTERN.search(title or ""))


async def _fetch_item(client: httpx.AsyncClient, item_id: int) -> dict | None:
    try:
        response = await client.get(f"{HN_BASE_URL}/item/{item_id}.json")
        response.raise_for_status()
        return response.json()
    except httpx.HTTPError:
        return None


async def fetch_hackernews_stories(limit: int = 6) -> list[CandidateStory]:
    async with httpx.AsyncClient(timeout=15.0) as client:
        top_resp, best_resp = await asyncio.gather(
            client.get(f"{HN_BASE_URL}/topstories.json"),
            client.get(f"{HN_BASE_URL}/beststories.json"),
        )
        top_resp.raise_for_status()
        best_resp.raise_for_status()

        combined_ids = list(
            dict.fromkeys((top_resp.json()[:35] or []) + (best_resp.json()[:20] or []))
        )
        items = await asyncio.gather(*[_fetch_item(client, item_id) for item_id in combined_ids])

        candidates: list[CandidateStory] = []
        fallback_candidates: list[CandidateStory] = []

        for item in items:
            if not item or item.get("type") != "story" or item.get("dead") or item.get("deleted"):
                continue
            title = (item.get("title") or "").strip()
            url = (item.get("url") or "").strip()
            if not title or not url:
                continue

            score = int(item.get("score") or 0)
            descendants = int(item.get("descendants") or 0)
            story = CandidateStory(
                title=title,
                url=url,
                source="hackernews",
                raw_content=f"Trending on Hacker News with {score} upvotes and {descendants} engineering comments.",
                score_hint=score,
                author=item.get("by"),
            )
            if matches_tech_keywords(title):
                candidates.append(story)
            else:
                fallback_candidates.append(story)

        candidates.sort(key=lambda s: s.score_hint, reverse=True)
        if len(candidates) < limit:
            fallback_candidates.sort(key=lambda s: s.score_hint, reverse=True)
            candidates.extend(fallback_candidates[: limit - len(candidates)])

        selected = candidates[:limit]
        enriched = await asyncio.gather(
            *[
                enrich_story_from_url(client, story, timeout=6.0, fallback_img_tag=True)
                for story in selected
            ]
        )
        return list(enriched)
