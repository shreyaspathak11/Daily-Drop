import asyncio
import re

import feedparser
import httpx

from app.config.constants import (
    AI_LAB_OFFICIAL_FEEDS,
    GLOBAL_AI_AND_TECH_FEEDS,
    INDIAN_AI_FEEDS,
    NEWS_BOT_USER_AGENT,
)
from app.models.crawler import CandidateStory
from app.services.article_scraper_service import ArticleScraperService
from app.utils.content_filters import is_ai_relevant
from app.utils.text_cleaning import strip_html
from app.utils.url_utils import interleave_buckets, normalize_url


class TechFeedsCrawlerService:
    """Fetches global AI lab blogs, tech newsrooms, and AI-filtered Indian AI feeds."""

    def __init__(self, scraper: ArticleScraperService | None = None) -> None:
        self.scraper = scraper or ArticleScraperService()

    def _extract_entry_image(self, entry: object) -> str | None:
        for attr in ("media_content", "media_thumbnail", "enclosures"):
            for item in getattr(entry, attr, None) or []:
                if isinstance(item, dict):
                    url = item.get("url") or item.get("href")
                    if url and str(url).startswith("http"):
                        return str(url)

        raw_html = str(getattr(entry, "summary", "") or "")
        content_list = getattr(entry, "content", None) or []
        if content_list and isinstance(content_list[0], dict):
            raw_html = f"{raw_html} {content_list[0].get('value', '')}"
        match = re.search(
            r'<img[^>]+src=["\'](https?://[^"\']+)["\']', raw_html, flags=re.IGNORECASE
        )
        return match.group(1) if match else None

    def parse_feed(
        self,
        xml_text: str,
        publisher_name: str,
        limit: int = 3,
        require_ai_match: bool = False,
        region_hint: str | None = None,
    ) -> list[CandidateStory]:
        parsed = feedparser.parse(xml_text)
        candidates: list[CandidateStory] = []
        seen_urls: set[str] = set()

        for entry in parsed.entries:
            title = strip_html(getattr(entry, "title", ""))
            url = str(getattr(entry, "link", "")).strip()
            summary = strip_html(getattr(entry, "summary", ""))
            if not title or not url or url in seen_urls:
                continue
            if require_ai_match and not is_ai_relevant(title, summary):
                continue
            seen_urls.add(url)

            prefix = f"[{region_hint} · {publisher_name}]" if region_hint else f"[{publisher_name}]"
            lab_names = {name for name, _ in AI_LAB_OFFICIAL_FEEDS}
            score_hint = (
                245 if publisher_name in lab_names else 215 if region_hint == "India AI" else 190
            )
            candidates.append(
                CandidateStory(
                    title=title[:200],
                    url=url,
                    source="rss",
                    raw_content=f"{prefix} {summary[:2200] or title}",
                    score_hint=score_hint,
                    author=publisher_name,
                    og_image_url=self._extract_entry_image(entry),
                    published_hint=getattr(entry, "published", None),
                )
            )
            if len(candidates) >= limit:
                break

        return candidates

    async def fetch(self, limit: int = 8) -> list[CandidateStory]:
        async with httpx.AsyncClient(timeout=12.0, follow_redirects=True) as client:

            async def load_single(
                name: str,
                url: str,
                require_ai_match: bool = False,
                region_hint: str | None = None,
            ) -> list[CandidateStory]:
                try:
                    resp = await client.get(url, headers={"User-Agent": NEWS_BOT_USER_AGENT})
                    resp.raise_for_status()
                    return self.parse_feed(
                        resp.text,
                        publisher_name=name,
                        limit=2,
                        require_ai_match=require_ai_match,
                        region_hint=region_hint,
                    )
                except Exception:
                    return []

            lab_buckets, global_buckets, india_buckets = await asyncio.gather(
                asyncio.gather(*[load_single(name, url) for name, url in AI_LAB_OFFICIAL_FEEDS]),
                asyncio.gather(*[load_single(name, url) for name, url in GLOBAL_AI_AND_TECH_FEEDS]),
                asyncio.gather(
                    *[
                        load_single(name, url, require_ai_match=require_ai, region_hint="India AI")
                        for name, url, require_ai in INDIAN_AI_FEEDS
                    ]
                ),
            )

            lab_stories = interleave_buckets(list(lab_buckets))
            global_stories = interleave_buckets(list(global_buckets))
            india_stories = interleave_buckets(list(india_buckets))

            # Guarantee balanced slots across Official AI Labs, Indian Press, and Global Tech Newsrooms
            lab_quota = min(len(lab_stories), max(3, limit // 3))
            india_quota = min(len(india_stories), max(3, limit // 3))
            ordered_pool = (
                lab_stories[:lab_quota]
                + india_stories[:india_quota]
                + global_stories
                + lab_stories[lab_quota:]
                + india_stories[india_quota:]
            )

            selected: list[CandidateStory] = []
            seen_urls: set[str] = set()

            for story in ordered_pool:
                if len(selected) >= limit:
                    break
                key = normalize_url(story.url)
                if key not in seen_urls:
                    seen_urls.add(key)
                    selected.append(story)

            enriched = await asyncio.gather(
                *[self.scraper.enrich_story(client, story, timeout=6.5) for story in selected]
            )
            return list(enriched)
