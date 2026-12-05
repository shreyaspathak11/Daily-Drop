import asyncio
import re
from urllib.parse import urljoin

from bs4 import BeautifulSoup
import feedparser
import httpx

from app.config.constants import (
    ANTHROPIC_BASE_URL,
    ANTHROPIC_CATEGORY_SLUGS,
    ANTHROPIC_NEWS_PAGE_URL,
    ANTHROPIC_RSS_FEEDS,
    BOT_USER_AGENT,
)
from app.models.crawler import CandidateStory
from app.services.article_scraper_service import ArticleScraperService
from app.utils.text_cleaning import strip_html
from app.utils.url_utils import normalize_url


class AnthropicCrawlerService:
    """Fetches official Anthropic newsroom posts and engineering RSS updates."""

    def __init__(self, scraper: ArticleScraperService | None = None) -> None:
        self.scraper = scraper or ArticleScraperService()

    def parse_feed(self, xml_text: str, limit: int = 5) -> list[CandidateStory]:
        parsed = feedparser.parse(xml_text)
        candidates: list[CandidateStory] = []
        seen_urls: set[str] = set()

        for entry in parsed.entries:
            title = strip_html(getattr(entry, "title", ""))
            url = str(getattr(entry, "link", "")).strip()
            summary = strip_html(getattr(entry, "summary", ""))
            if not title or not url or url in seen_urls:
                continue
            seen_urls.add(url)

            candidates.append(
                CandidateStory(
                    title=title[:200],
                    url=url,
                    source="anthropic",
                    raw_content=summary[:2400] or f"Official Anthropic announcement: {title}",
                    score_hint=260,
                    author="Anthropic",
                    published_hint=getattr(entry, "published", None),
                )
            )
            if len(candidates) >= limit:
                break

        return candidates

    async def _scrape_news_page(
        self,
        client: httpx.AsyncClient,
        limit: int,
    ) -> list[CandidateStory]:
        try:
            response = await client.get(
                ANTHROPIC_NEWS_PAGE_URL,
                headers={"User-Agent": BOT_USER_AGENT},
                timeout=10.0,
                follow_redirects=True,
            )
            response.raise_for_status()
        except Exception:
            return []

        soup = BeautifulSoup(response.text, "html.parser")
        candidates: list[CandidateStory] = []
        seen_urls: set[str] = set()

        for anchor in soup.find_all("a", href=True):
            href = str(anchor["href"]).strip()
            if not href.startswith("/news/") or href in ANTHROPIC_CATEGORY_SLUGS or len(href) < 8:
                continue
            full_url = urljoin(ANTHROPIC_BASE_URL, href)
            if full_url in seen_urls:
                continue

            heading = anchor.find(["h1", "h2", "h3", "h4"])
            raw_text = (
                heading.get_text(" ", strip=True) if heading else anchor.get_text(" ", strip=True)
            )
            title = re.sub(r"\s+", " ", raw_text).strip()[:160]
            if len(title) < 12:
                continue

            seen_urls.add(full_url)
            candidates.append(
                CandidateStory(
                    title=title,
                    url=full_url,
                    source="anthropic",
                    raw_content=f"Official Anthropic news post: {title}",
                    score_hint=280,
                    author="Anthropic",
                )
            )
            if len(candidates) >= limit:
                break

        return candidates

    async def fetch(self, limit: int = 5) -> list[CandidateStory]:
        async with httpx.AsyncClient(timeout=12.0, follow_redirects=True) as client:

            async def load_feed(feed_url: str) -> list[CandidateStory]:
                try:
                    resp = await client.get(feed_url, headers={"User-Agent": BOT_USER_AGENT})
                    resp.raise_for_status()
                    return self.parse_feed(resp.text, limit=limit)
                except Exception:
                    return []

            page_stories, feed_news, feed_eng = await asyncio.gather(
                self._scrape_news_page(client, limit=limit),
                load_feed(ANTHROPIC_RSS_FEEDS[0]),
                load_feed(ANTHROPIC_RSS_FEEDS[1]),
            )

            combined: list[CandidateStory] = []
            seen_urls: set[str] = set()
            for bucket in (page_stories[:2], feed_eng[:2], feed_news[:3], page_stories[2:]):
                for story in bucket:
                    key = normalize_url(story.url)
                    if key not in seen_urls:
                        seen_urls.add(key)
                        combined.append(story)

            enriched = await asyncio.gather(
                *[
                    self.scraper.enrich_story(client, story, timeout=7.0)
                    for story in combined[:limit]
                ]
            )
            return list(enriched)
