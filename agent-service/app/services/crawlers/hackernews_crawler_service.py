import asyncio

import httpx

from app.config.constants import HACKERNEWS_API_BASE_URL
from app.models.crawler import CandidateStory
from app.services.article_scraper_service import ArticleScraperService
from app.utils.content_filters import matches_tech_keywords


class HackerNewsCrawlerService:
    """Fetches top and best AI/engineering discussions from the official Hacker News API."""

    def __init__(self, scraper: ArticleScraperService | None = None) -> None:
        self.scraper = scraper or ArticleScraperService()

    async def _fetch_item(self, client: httpx.AsyncClient, item_id: int) -> dict | None:
        try:
            response = await client.get(f"{HACKERNEWS_API_BASE_URL}/item/{item_id}.json")
            response.raise_for_status()
            return response.json()
        except httpx.HTTPError:
            return None

    async def fetch(self, limit: int = 6) -> list[CandidateStory]:
        async with httpx.AsyncClient(timeout=15.0) as client:
            top_resp, best_resp = await asyncio.gather(
                client.get(f"{HACKERNEWS_API_BASE_URL}/topstories.json"),
                client.get(f"{HACKERNEWS_API_BASE_URL}/beststories.json"),
            )
            top_resp.raise_for_status()
            best_resp.raise_for_status()

            combined_ids = list(
                dict.fromkeys((top_resp.json()[:35] or []) + (best_resp.json()[:20] or []))
            )
            items = await asyncio.gather(
                *[self._fetch_item(client, item_id) for item_id in combined_ids]
            )

            candidates: list[CandidateStory] = []
            fallback_candidates: list[CandidateStory] = []

            for item in items:
                if (
                    not item
                    or item.get("type") != "story"
                    or item.get("dead")
                    or item.get("deleted")
                ):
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

            enriched = await asyncio.gather(
                *[
                    self.scraper.enrich_story(client, story, timeout=6.0, fallback_img_tag=True)
                    for story in candidates[:limit]
                ]
            )
            return list(enriched)
