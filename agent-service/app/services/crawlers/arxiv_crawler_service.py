import asyncio

import feedparser
import httpx

from app.config.constants import (
    ARXIV_ATOM_QUERY_URL,
    ARXIV_RSS_FEEDS,
    ARXIV_USER_AGENT,
    HF_DAILY_PAPERS_API_URL,
)
from app.models.crawler import CandidateStory
from app.utils.text_cleaning import strip_arxiv_prefix
from app.utils.url_utils import canonical_arxiv_url


class ArxivCrawlerService:
    """Fetches trending Hugging Face Daily Papers and fresh arXiv AI/ML/SE/Robotics research papers."""

    def parse_arxiv_feed(self, xml_text: str, limit: int = 8) -> list[CandidateStory]:
        parsed = feedparser.parse(xml_text)
        candidates: list[CandidateStory] = []
        seen_urls: set[str] = set()

        for entry in parsed.entries:
            title = strip_arxiv_prefix(getattr(entry, "title", ""))
            url = canonical_arxiv_url(getattr(entry, "link", ""))
            summary = strip_arxiv_prefix(getattr(entry, "summary", ""))
            if not title or not url or len(summary) < 35 or url in seen_urls:
                continue

            seen_urls.add(url)
            candidates.append(
                CandidateStory(
                    title=title,
                    url=url,
                    source="arxiv",
                    raw_content=f"[Research Paper] {summary[:2600]}",
                    score_hint=84,
                    author=getattr(entry, "author", None),
                    published_hint=getattr(entry, "published", None),
                )
            )
            if len(candidates) >= limit:
                break

        return candidates

    def parse_hf_daily_papers(self, payload: object, limit: int = 8) -> list[CandidateStory]:
        if not isinstance(payload, list):
            return []

        candidates: list[CandidateStory] = []
        seen_urls: set[str] = set()

        for item in payload:
            if not isinstance(item, dict):
                continue
            paper = item.get("paper") if isinstance(item.get("paper"), dict) else {}
            paper_id = str(paper.get("id") or "").strip()
            title = strip_arxiv_prefix(str(item.get("title") or paper.get("title") or ""))
            summary = strip_arxiv_prefix(
                str(item.get("summary") or paper.get("ai_summary") or paper.get("summary") or "")
            )
            if not paper_id or not title or len(summary) < 80:
                continue

            url = f"https://arxiv.org/abs/{paper_id}"
            if url in seen_urls:
                continue
            seen_urls.add(url)

            upvotes = int(paper.get("upvotes") or item.get("upvotes") or 0)
            thumb = str(item.get("thumbnail") or "").strip() or None
            if thumb and not thumb.startswith("http"):
                thumb = None

            raw_authors = paper.get("authors") or []
            first_author = None
            if isinstance(raw_authors, list) and raw_authors and isinstance(raw_authors[0], dict):
                first_author = str(raw_authors[0].get("name") or "") or None

            ai_keywords = paper.get("ai_keywords") or []
            keywords_line = (
                f" Key topics: {', '.join(str(k) for k in ai_keywords[:6])}."
                if isinstance(ai_keywords, list) and ai_keywords
                else ""
            )

            candidates.append(
                CandidateStory(
                    title=title[:200],
                    url=url,
                    source="arxiv",
                    raw_content=f"[Trending AI Research Paper · {upvotes} HF upvotes] {summary[:2400]}{keywords_line}",
                    score_hint=min(98, 86 + min(12, upvotes // 5)),
                    author=first_author,
                    og_image_url=thumb,
                    published_hint=str(item.get("publishedAt") or paper.get("publishedAt") or ""),
                )
            )
            if len(candidates) >= limit:
                break

        return candidates

    async def _fetch_feed_xml(self, client: httpx.AsyncClient, feed_url: str) -> str:
        try:
            response = await client.get(feed_url, headers={"User-Agent": ARXIV_USER_AGENT})
            response.raise_for_status()
            return response.text
        except httpx.HTTPError:
            return ""

    async def _fetch_hf_papers(self, client: httpx.AsyncClient, limit: int) -> list[CandidateStory]:
        try:
            response = await client.get(
                HF_DAILY_PAPERS_API_URL,
                headers={"User-Agent": ARXIV_USER_AGENT},
            )
            response.raise_for_status()
            return self.parse_hf_daily_papers(response.json(), limit=limit)
        except Exception:
            return []

    async def fetch(self, limit: int = 8) -> list[CandidateStory]:
        async with httpx.AsyncClient(timeout=20.0, follow_redirects=True) as client:
            results = await asyncio.gather(
                self._fetch_hf_papers(client, limit=max(4, limit)),
                *[self._fetch_feed_xml(client, url) for url in ARXIV_RSS_FEEDS],
            )
            hf_papers: list[CandidateStory] = results[0]  # type: ignore[assignment]
            xml_docs: list[str] = list(results[1:])  # type: ignore[arg-type]

            candidates: list[CandidateStory] = []
            seen_urls: set[str] = set()

            for paper in hf_papers:
                if paper.url not in seen_urls:
                    seen_urls.add(paper.url)
                    candidates.append(paper)

            per_feed_limit = max(2, limit // 2)
            for xml_text in xml_docs:
                if not xml_text:
                    continue
                for paper in self.parse_arxiv_feed(xml_text, limit=per_feed_limit):
                    if paper.url not in seen_urls:
                        seen_urls.add(paper.url)
                        candidates.append(paper)

            if len(candidates) < max(3, limit // 2):
                fallback_xml = await self._fetch_feed_xml(client, ARXIV_ATOM_QUERY_URL)
                if fallback_xml:
                    for paper in self.parse_arxiv_feed(fallback_xml, limit=limit * 2):
                        if paper.url not in seen_urls:
                            seen_urls.add(paper.url)
                            candidates.append(paper)

        return candidates[:limit]
