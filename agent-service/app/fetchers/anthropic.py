import asyncio
import re
from urllib.parse import urljoin

from bs4 import BeautifulSoup
import feedparser
import httpx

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


def _strip_html(text: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", text or "")).strip()


def parse_anthropic_feed(xml_text: str, limit: int = 5) -> list[CandidateStory]:
    parsed = feedparser.parse(xml_text)
    candidates: list[CandidateStory] = []
    seen_urls: set[str] = set()

    for entry in parsed.entries:
        title = _strip_html(getattr(entry, "title", ""))
        url = str(getattr(entry, "link", "")).strip()
        summary = _strip_html(getattr(entry, "summary", ""))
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


async def _enrich_anthropic_article(
    client: httpx.AsyncClient, story: CandidateStory
) -> CandidateStory:
    try:
        response = await client.get(
            story.url,
            headers={"User-Agent": "DailyDropBot/1.0 (+https://dailydrop.dev)"},
            timeout=7.0,
            follow_redirects=True,
        )
        if not response.is_success:
            return story

        soup = BeautifulSoup(response.text[:160000], "html.parser")
        for tag in soup(["script", "style", "nav", "footer", "noscript", "svg"]):
            tag.decompose()

        og_image = soup.find("meta", attrs={"property": "og:image"}) or soup.find(
            "meta", attrs={"name": "twitter:image"}
        )
        if og_image and og_image.get("content"):
            story.og_image_url = urljoin(story.url, str(og_image.get("content")).strip())

        meta_desc = soup.find("meta", attrs={"name": "description"}) or soup.find(
            "meta", attrs={"property": "og:description"}
        )
        paragraphs = [
            re.sub(r"\s+", " ", p.get_text(" ", strip=True))
            for p in soup.find_all("p")
        ]
        good_paragraphs = [p for p in paragraphs if 50 <= len(p) <= 450][:6]
        parts: list[str] = []
        if meta_desc and meta_desc.get("content"):
            parts.append(str(meta_desc.get("content")).strip())
        parts.extend(good_paragraphs)
        if parts:
            story.raw_content = " ".join(parts)[:2500]
    except Exception:
        pass
    return story


async def _scrape_anthropic_news_page(
    client: httpx.AsyncClient, limit: int
) -> list[CandidateStory]:
    try:
        response = await client.get(
            ANTHROPIC_NEWS_PAGE,
            headers={"User-Agent": "DailyDropBot/1.0 (+https://dailydrop.dev)"},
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
        raw_text = (
            heading.get_text(" ", strip=True)
            if heading
            else anchor.get_text(" ", strip=True)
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


async def fetch_anthropic_news(limit: int = 5) -> list[CandidateStory]:
    async with httpx.AsyncClient(timeout=12.0, follow_redirects=True) as client:
        async def load_feed(feed_url: str) -> list[CandidateStory]:
            try:
                r = await client.get(
                    feed_url,
                    headers={"User-Agent": "DailyDropBot/1.0"},
                )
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
        # Interleave live Anthropic newsroom, engineering, and news RSS
        for bucket in (page_stories[:2], feed_eng[:2], feed_news[:3], page_stories[2:]):
            for story in bucket:
                key = story.url.rstrip("/")
                if key not in seen_urls:
                    seen_urls.add(key)
                    combined.append(story)

        selected = combined[:limit]
        enriched = await asyncio.gather(
            *[_enrich_anthropic_article(client, story) for story in selected]
        )
        return list(enriched)

