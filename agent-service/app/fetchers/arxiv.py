import asyncio
import re

import feedparser
import httpx

from app.models.schemas import CandidateStory

ARXIV_RSS_FEEDS = (
    "https://rss.arxiv.org/rss/cs.AI",
    "https://rss.arxiv.org/rss/cs.LG",
    "https://rss.arxiv.org/rss/cs.SE",
)

# arXiv RSS feeds can be empty on weekends/holidays; Atom query API always returns latest papers
ARXIV_API_FALLBACK_URL = (
    "https://export.arxiv.org/api/query"
    "?search_query=cat:cs.AI+OR+cat:cs.LG+OR+cat:cs.SE"
    "&sortBy=submittedDate&sortOrder=descending&max_results=12"
)


def _strip_html(text: str) -> str:
    cleaned = re.sub(r"<[^>]+>", " ", text or "")
    cleaned = re.sub(r"^arXiv:\S+\s+Announce Type:\s+\S+\s+Abstract:\s*", "", cleaned, flags=re.IGNORECASE)
    return re.sub(r"\s+", " ", cleaned).strip()


def parse_arxiv_feed(xml_text: str, limit: int = 8) -> list[CandidateStory]:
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
        author = getattr(entry, "author", None)
        published = getattr(entry, "published", None)
        candidates.append(
            CandidateStory(
                title=title,
                url=url,
                source="arxiv",
                raw_content=summary[:2500],
                score_hint=80,
                author=author,
                published_hint=published,
            )
        )
        if len(candidates) >= limit:
            break

    return candidates


async def _fetch_feed_xml(client: httpx.AsyncClient, feed_url: str) -> str:
    try:
        response = await client.get(
            feed_url,
            headers={"User-Agent": "DailyDrop-ArXivReader/1.0"},
        )
        response.raise_for_status()
        return response.text
    except httpx.HTTPError:
        return ""


async def fetch_arxiv_papers(limit: int = 6) -> list[CandidateStory]:
    async with httpx.AsyncClient(timeout=20.0, follow_redirects=True) as client:
        xml_docs = await asyncio.gather(
            *[_fetch_feed_xml(client, url) for url in ARXIV_RSS_FEEDS]
        )

        candidates: list[CandidateStory] = []
        seen_urls: set[str] = set()
        per_feed_limit = max(3, limit)

        for xml_text in xml_docs:
            if not xml_text:
                continue
            for paper in parse_arxiv_feed(xml_text, limit=per_feed_limit):
                if paper.url not in seen_urls:
                    seen_urls.add(paper.url)
                    candidates.append(paper)

        if len(candidates) < max(2, limit // 2):
            fallback_xml = await _fetch_feed_xml(client, ARXIV_API_FALLBACK_URL)
            if fallback_xml:
                for paper in parse_arxiv_feed(fallback_xml, limit=limit * 2):
                    if paper.url not in seen_urls:
                        seen_urls.add(paper.url)
                        candidates.append(paper)

    return candidates[:limit]
