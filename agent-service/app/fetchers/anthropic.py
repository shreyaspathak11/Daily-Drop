import asyncio
import re
from urllib.parse import urljoin

from bs4 import BeautifulSoup
import feedparser
import httpx

from app.fetchers.html_scraper import BOT_USER_AGENT, enrich_story_from_url, strip_html
from app.models.schemas import CandidateStory

ANTHROPIC_FEEDS = (
    "https://raw.githubusercontent.com/Olshansk/rss-feeds/main/feeds/feed_anthropic_news.xml",
    "https://raw.githubusercontent.com/Olshansk/rss-feeds/main/feeds/feed_anthropic_engineering.xml",
)

ANTHROPIC_NEWS_PAGE = "https://www.anthropic.com/news"

CATEGORY_SLUGS = {
    "/news/announcements",
    "/news/features",
    "/news/policy",
    "/news/product",
    "/news/research",
    "/news/company",
}


def parse_anthropic_feed(xml_text: str, limit: int = 5) -> list[CandidateStory]:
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


async def _scrape_anthropic_news_page(
    client: httpx.AsyncClient, limit: int
) -> list[CandidateStory]:
    try:
        response = await client.get(
            ANTHROPIC_NEWS_PAGE,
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
        if not href.startswith("/news/") or href in CATEGORY_SLUGS or len(href) < 8:
            continue
        full_url = urljoin("https://www.anthropic.com", href)
        if full_url in seen_urls:
            continue

        heading = anchor.find(["h1", "h2", "h3", "h4"])
        raw_text = heading.get_text(" ", strip=True) if heading else anchor.get_text(" ", strip=True)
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


async def fetch_anthropic_news(limit: int = 5) -> list[CandidateStory]:
    async with httpx.AsyncClient(timeout=12.0, follow_redirects=True) as client:
        async def load_feed(feed_url: str) -> list[CandidateStory]:
            try:
                r = await client.get(feed_url, headers={"User-Agent": BOT_USER_AGENT})
                r.raise_for_status()
                return parse_anthropic_feed(r.text, limit=limit)
            except Exception:
                return []

        page_stories, feed_news, feed_eng = await asyncio.gather(
            _scrape_anthropic_news_page(client, limit=limit),
            load_feed(ANTHROPIC_FEEDS[0]),
            load_feed(ANTHROPIC_FEEDS[1]),
        )

        combined: list[CandidateStory] = []
        seen_urls: set[str] = set()
        for bucket in (page_stories[:2], feed_eng[:2], feed_news[:3], page_stories[2:]):
            for story in bucket:
                key = story.url.rstrip("/")
                if key not in seen_urls:
                    seen_urls.add(key)
                    combined.append(story)

        selected = combined[:limit]
        enriched = await asyncio.gather(
            *[enrich_story_from_url(client, story, timeout=7.0) for story in selected]
        )
        return list(enriched)
