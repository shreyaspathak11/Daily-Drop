import asyncio

import feedparser
import httpx

from app.config.constants import (
    BREAKING_TECH_FEEDS,
    NEWS_BOT_USER_AGENT,
    PARALLEL_SEARCH_API_URL,
    PARALLEL_SEARCH_QUERIES,
    TAVILY_SEARCH_API_URL,
    WEB_NEWS_GLOBAL_QUERY,
    WEB_NEWS_INDIA_QUERY,
)
from app.config.settings import Settings
from app.models.crawler import CandidateStory
from app.services.article_scraper_service import ArticleScraperService
from app.utils.text_cleaning import strip_html
from app.utils.url_utils import interleave_buckets, normalize_url


class WebNewsCrawlerService:
    """Fetches breaking global & Indian AI news via Parallel Search, Tavily, or press RSS feeds."""

    def __init__(
        self,
        settings: Settings,
        scraper: ArticleScraperService | None = None,
    ) -> None:
        self.settings = settings
        self.scraper = scraper or ArticleScraperService()

    def parse_results(
        self,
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
                    str(item.get("content") or item.get("description") or item.get("snippet") or "")
                )
            image = item.get("image") or item.get("thumbnail")
            if isinstance(image, dict):
                image = image.get("src") or image.get("url")

            if not title or not url or not url.startswith("http") or url in seen_urls:
                continue
            seen_urls.add(url)

            body = snippet[:2600]
            if not body:
                body = title
            elif len(body) < 120 and title.lower() not in body.lower():
                body = f"{title}. {body}"

            candidates.append(
                CandidateStory(
                    title=title[:200],
                    url=url,
                    source="rss",
                    raw_content=f"[{provider_label}] {body}",
                    score_hint=220 if "India" in provider_label else 210,
                    author=provider_label,
                    og_image_url=str(image).strip()
                    if isinstance(image, str) and image.startswith("http")
                    else None,
                )
            )
            if len(candidates) >= limit:
                break

        return candidates

    async def _fetch_parallel(self, client: httpx.AsyncClient, limit: int) -> list[CandidateStory]:
        resp = await client.post(
            PARALLEL_SEARCH_API_URL,
            headers={
                "x-api-key": self.settings.parallel_api_key,
                "Content-Type": "application/json",
                "parallel-beta": "search-extract-2025-10-10",
            },
            json={
                "objective": "Find today's most important global and Indian AI, LLM, chip, and software engineering news stories",
                "search_queries": list(PARALLEL_SEARCH_QUERIES),
                "max_results": limit,
                "max_chars_per_result": 1800,
            },
            timeout=15.0,
        )
        resp.raise_for_status()
        return self.parse_results(resp.json().get("results") or [], "Parallel Search", limit=limit)

    async def _fetch_tavily(self, client: httpx.AsyncClient, limit: int) -> list[CandidateStory]:
        global_limit = max(2, limit - 2)
        india_limit = max(2, limit - global_limit)

        async def query_tavily(query: str, label: str, max_results: int) -> list[CandidateStory]:
            resp = await client.post(
                TAVILY_SEARCH_API_URL,
                json={
                    "api_key": self.settings.tavily_api_key,
                    "query": query,
                    "topic": "news",
                    "days": 2,
                    "max_results": max_results,
                    "include_images": False,
                },
                timeout=15.0,
            )
            resp.raise_for_status()
            return self.parse_results(resp.json().get("results") or [], label, limit=max_results)

        global_res, india_res = await asyncio.gather(
            query_tavily(WEB_NEWS_GLOBAL_QUERY, "Tavily News", global_limit),
            query_tavily(WEB_NEWS_INDIA_QUERY, "Tavily India AI", india_limit),
            return_exceptions=True,
        )
        combined: list[CandidateStory] = []
        seen: set[str] = set()
        for bucket in (india_res, global_res):
            if isinstance(bucket, list):
                for story in bucket:
                    key = normalize_url(story.url)
                    if key not in seen:
                        seen.add(key)
                        combined.append(story)
        return combined[:limit]

    async def _fetch_breaking_press_rss(
        self,
        client: httpx.AsyncClient,
        limit: int,
    ) -> list[CandidateStory]:
        async def load_feed(name: str, url: str) -> list[CandidateStory]:
            try:
                resp = await client.get(url, headers={"User-Agent": NEWS_BOT_USER_AGENT})
                resp.raise_for_status()
                parsed = feedparser.parse(resp.text)
                items: list[dict] = []
                for entry in parsed.entries[:4]:
                    media = getattr(entry, "media_content", None) or []
                    thumb = getattr(entry, "media_thumbnail", None) or []
                    image = (
                        media[0].get("url") if media and isinstance(media[0], dict) else None
                    ) or (thumb[0].get("url") if thumb and isinstance(thumb[0], dict) else None)
                    items.append(
                        {
                            "title": getattr(entry, "title", ""),
                            "url": getattr(entry, "link", ""),
                            "description": getattr(entry, "summary", ""),
                            "image": image,
                        }
                    )
                return self.parse_results(items, name, limit=3)
            except Exception:
                return []

        buckets = await asyncio.gather(*[load_feed(name, url) for name, url in BREAKING_TECH_FEEDS])
        return interleave_buckets(list(buckets))[:limit]

    async def fetch(self, limit: int = 8) -> list[CandidateStory]:
        async with httpx.AsyncClient(timeout=15.0, follow_redirects=True) as client:
            api_stories: list[CandidateStory] = []

            if self.settings.parallel_api_key:
                try:
                    api_stories = await self._fetch_parallel(client, max(4, limit // 2))
                except Exception:
                    api_stories = []

            if not api_stories and self.settings.tavily_api_key:
                try:
                    api_stories = await self._fetch_tavily(client, max(4, limit // 2))
                except Exception:
                    api_stories = []

            # Always combine breaking global press RSS with search API results for broad coverage.
            rss_stories = await self._fetch_breaking_press_rss(client, limit)

            stories: list[CandidateStory] = []
            seen_urls: set[str] = set()
            for story in interleave_buckets([api_stories, rss_stories]):
                key = normalize_url(story.url)
                if key not in seen_urls:
                    seen_urls.add(key)
                    stories.append(story)
                if len(stories) >= limit:
                    break

            enriched = await asyncio.gather(
                *[
                    self.scraper.enrich_story(
                        client,
                        story,
                        timeout=6.0,
                        skip_domains=("news.google.com",),
                    )
                    for story in stories[:limit]
                ]
            )
            return list(enriched)
