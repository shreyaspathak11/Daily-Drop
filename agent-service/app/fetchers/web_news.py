import asyncio

import feedparser
import httpx

from app.config import Settings
from app.fetchers.html_scraper import enrich_story_from_url, strip_html
from app.models.schemas import CandidateStory

BREAKING_TECH_FEEDS: tuple[tuple[str, str], ...] = (
    ("Wired AI", "https://www.wired.com/feed/tag/ai/latest/rss"),
    ("Ars Technica", "https://feeds.arstechnica.com/arstechnica/technology-lab"),
    (
        "India AI News",
        "https://news.google.com/rss/search?q=(India+AI+OR+IndiaAI+OR+Sarvam+AI+OR+Krutrim+OR+BharatGen+OR+%22Indian+AI%22)+when:2d&hl=en-IN&gl=IN&ceid=IN:en",
    ),
    (
        "Global AI News",
        "https://news.google.com/rss/search?q=(AI+OR+OpenAI+OR+Anthropic+OR+Nvidia+OR+DeepMind+OR+LLM)+when:1d&hl=en-US&gl=US&ceid=US:en",
    ),
)

SEARCH_QUERY = "latest AI software engineering developer tools model releases news today"
INDIA_SEARCH_QUERY = "latest India AI startups IndiaAI Mission Sarvam Krutrim BharatGen tech news today"


def parse_web_news_results(
    items: list[dict],
    provider_label: str,
    limit: int = 6,
) -> list[CandidateStory]:
    candidates: list[CandidateStory] = []
    seen_urls: set[str] = set()

    for item in items:
        title = strip_html(str(item.get("title") or ""))
        url = str(item.get("url") or item.get("link") or "").strip()
        excerpts = item.get("excerpts")
        if isinstance(excerpts, list):
            snippet = " ".join(strip_html(str(x)) for x in excerpts)
        else:
            snippet = strip_html(
                str(
                    item.get("content")
                    or item.get("description")
                    or item.get("snippet")
                    or ""
                )
            )
        image = item.get("image") or item.get("thumbnail")
        if isinstance(image, dict):
            image = image.get("src") or image.get("url")

        if not title or not url or not url.startswith("http") or url in seen_urls:
            continue
        seen_urls.add(url)

        candidates.append(
            CandidateStory(
                title=title[:200],
                url=url,
                source="rss",
                raw_content=f"[{provider_label}] {snippet[:2600] or title}",
                score_hint=220 if "India" in provider_label else 210,
                author=provider_label,
                og_image_url=str(image).strip() if isinstance(image, str) and image.startswith("http") else None,
            )
        )
        if len(candidates) >= limit:
            break

    return candidates


async def _fetch_parallel(client: httpx.AsyncClient, api_key: str, limit: int) -> list[CandidateStory]:
    resp = await client.post(
        "https://api.parallel.ai/v1beta/search",
        headers={
            "x-api-key": api_key,
            "Content-Type": "application/json",
            "parallel-beta": "search-extract-2025-10-10",
        },
        json={
            "objective": "Find today's most important global and Indian AI, LLM, chip, and software engineering news stories",
            "search_queries": [
                "AI news OpenAI Anthropic Google DeepMind Nvidia today",
                "India AI news IndiaAI Mission Sarvam AI Krutrim Indian AI startups today",
                "software engineering developer tools release today",
            ],
            "max_results": limit,
            "max_chars_per_result": 1800,
        },
        timeout=15.0,
    )
    resp.raise_for_status()
    return parse_web_news_results(resp.json().get("results") or [], "Parallel Search", limit=limit)


async def _fetch_tavily(client: httpx.AsyncClient, api_key: str, limit: int) -> list[CandidateStory]:
    global_limit = max(2, limit - 2)
    india_limit = max(2, limit - global_limit)

    async def query_tavily(query: str, label: str, max_results: int) -> list[CandidateStory]:
        resp = await client.post(
            "https://api.tavily.com/search",
            json={
                "api_key": api_key,
                "query": query,
                "topic": "news",
                "days": 2,
                "max_results": max_results,
                "include_images": False,
            },
            timeout=15.0,
        )
        resp.raise_for_status()
        return parse_web_news_results(resp.json().get("results") or [], label, limit=max_results)

    global_res, india_res = await asyncio.gather(
        query_tavily(SEARCH_QUERY, "Tavily News", global_limit),
        query_tavily(INDIA_SEARCH_QUERY, "Tavily India AI", india_limit),
        return_exceptions=True,
    )
    combined: list[CandidateStory] = []
    seen: set[str] = set()
    for bucket in (india_res, global_res):
        if isinstance(bucket, list):
            for story in bucket:
                key = story.url.rstrip("/")
                if key not in seen:
                    seen.add(key)
                    combined.append(story)
    return combined[:limit]


async def _fetch_breaking_press_rss(client: httpx.AsyncClient, limit: int) -> list[CandidateStory]:
    async def load_feed(name: str, url: str) -> list[CandidateStory]:
        try:
            r = await client.get(url, headers={"User-Agent": "DailyDropNewsBot/1.0"})
            r.raise_for_status()
            parsed = feedparser.parse(r.text)
            items: list[dict] = []
            for entry in parsed.entries[:4]:
                media = getattr(entry, "media_content", None) or []
                thumb = getattr(entry, "media_thumbnail", None) or []
                image = (
                    (media[0].get("url") if media and isinstance(media[0], dict) else None)
                    or (thumb[0].get("url") if thumb and isinstance(thumb[0], dict) else None)
                )
                items.append(
                    {
                        "title": getattr(entry, "title", ""),
                        "url": getattr(entry, "link", ""),
                        "description": getattr(entry, "summary", ""),
                        "image": image,
                    }
                )
            return parse_web_news_results(items, name, limit=3)
        except Exception:
            return []

    buckets = await asyncio.gather(*[load_feed(name, url) for name, url in BREAKING_TECH_FEEDS])
    combined: list[CandidateStory] = []
    seen: set[str] = set()
    max_len = max((len(b) for b in buckets), default=0)
    for idx in range(max_len):
        for bucket in buckets:
            if idx < len(bucket):
                story = bucket[idx]
                key = story.url.rstrip("/")
                if key not in seen:
                    seen.add(key)
                    combined.append(story)
    return combined[:limit]


async def fetch_web_news_stories(settings: Settings, limit: int = 6) -> list[CandidateStory]:
    async with httpx.AsyncClient(timeout=15.0, follow_redirects=True) as client:
        stories: list[CandidateStory] = []

        if settings.parallel_api_key:
            try:
                stories = await _fetch_parallel(client, settings.parallel_api_key, limit)
            except Exception:
                stories = []

        if not stories and settings.tavily_api_key:
            try:
                stories = await _fetch_tavily(client, settings.tavily_api_key, limit)
            except Exception:
                stories = []

        if not stories:
            stories = await _fetch_breaking_press_rss(client, limit)

        enriched = await asyncio.gather(
            *[
                enrich_story_from_url(
                    client,
                    story,
                    timeout=6.0,
                    skip_domains=("news.google.com",),
                )
                for story in stories[:limit]
            ]
        )
        return list(enriched)
