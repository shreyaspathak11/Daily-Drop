import asyncio
import re

import feedparser
import httpx

from app.models.schemas import CandidateStory

# Curated community-upvoted AI & ML papers (includes abstracts, upvotes, and thumbnails)
HF_DAILY_PAPERS_API = "https://huggingface.co/api/daily_papers"

# Broad AI, ML, NLP/LLM, Vision, Software Engineering, and Robotics feeds from arXiv
ARXIV_RSS_FEEDS = (
    "https://rss.arxiv.org/rss/cs.AI",
    "https://rss.arxiv.org/rss/cs.LG",
    "https://rss.arxiv.org/rss/cs.CL",
    "https://rss.arxiv.org/rss/cs.CV",
    "https://rss.arxiv.org/rss/cs.SE",
    "https://rss.arxiv.org/rss/cs.RO",
)

# arXiv RSS feeds can be empty on weekends/holidays; Atom query API always returns latest papers
ARXIV_API_FALLBACK_URL = (
    "https://export.arxiv.org/api/query"
    "?search_query=cat:cs.AI+OR+cat:cs.LG+OR+cat:cs.CL+OR+cat:cs.CV+OR+cat:cs.SE+OR+cat:cs.RO"
    "&sortBy=submittedDate&sortOrder=descending&max_results=16"
)


def _strip_html(text: str) -> str:
    cleaned = re.sub(r"<[^>]+>", " ", text or "")
    cleaned = re.sub(
        r"^arXiv:\S+\s+Announce Type:\s+\S+\s+Abstract:\s*",
        "",
        cleaned,
        flags=re.IGNORECASE,
    )
    return re.sub(r"\s+", " ", cleaned).strip()


def _canonical_arxiv_url(raw_url: str) -> str:
    url = str(raw_url or "").strip()
    match = re.search(r"(\d{4}\.\d{4,5})(?:v\d+)?", url)
    if match and "arxiv.org" in url:
        return f"https://arxiv.org/abs/{match.group(1)}"
    return url


def parse_arxiv_feed(xml_text: str, limit: int = 8) -> list[CandidateStory]:
    parsed = feedparser.parse(xml_text)
    candidates: list[CandidateStory] = []
    seen_urls: set[str] = set()

    for entry in parsed.entries:
        title = _strip_html(getattr(entry, "title", ""))
        url = _canonical_arxiv_url(getattr(entry, "link", ""))
        summary = _strip_html(getattr(entry, "summary", ""))
        if not title or not url or len(summary) < 35 or url in seen_urls:
            continue

        seen_urls.add(url)
        author = getattr(entry, "author", None)
        published = getattr(entry, "published", None)
        candidates.append(
            CandidateStory(
                title=title,
                url=url,
                source="arxiv",
                raw_content=f"[Research Paper] {summary[:2600]}",
                score_hint=84,
                author=author,
                published_hint=published,
            )
        )
        if len(candidates) >= limit:
            break

    return candidates


def parse_hf_daily_papers(payload: object, limit: int = 8) -> list[CandidateStory]:
    """Parses Hugging Face Daily Papers API items into high-signal arXiv paper candidates."""
    if not isinstance(payload, list):
        return []

    candidates: list[CandidateStory] = []
    seen_urls: set[str] = set()

    for item in payload:
        if not isinstance(item, dict):
            continue
        paper = item.get("paper") if isinstance(item.get("paper"), dict) else {}
        paper_id = str(paper.get("id") or "").strip()
        title = _strip_html(str(item.get("title") or paper.get("title") or ""))
        summary = _strip_html(
            str(
                item.get("summary")
                or paper.get("ai_summary")
                or paper.get("summary")
                or ""
            )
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
        if isinstance(raw_authors, list) and raw_authors:
            first = raw_authors[0]
            if isinstance(first, dict) and first.get("name"):
                first_author = str(first["name"])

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


async def _fetch_hf_daily_papers(
    client: httpx.AsyncClient, limit: int
) -> list[CandidateStory]:
    try:
        response = await client.get(
            HF_DAILY_PAPERS_API,
            headers={"User-Agent": "DailyDrop-ArXivReader/1.0"},
        )
        response.raise_for_status()
        return parse_hf_daily_papers(response.json(), limit=limit)
    except Exception:
        return []


async def fetch_arxiv_papers(limit: int = 8) -> list[CandidateStory]:
    async with httpx.AsyncClient(timeout=20.0, follow_redirects=True) as client:
        hf_task = _fetch_hf_daily_papers(client, limit=max(4, limit))
        rss_tasks = [_fetch_feed_xml(client, url) for url in ARXIV_RSS_FEEDS]
        results = await asyncio.gather(hf_task, *rss_tasks)

        hf_papers: list[CandidateStory] = results[0]  # type: ignore[assignment]
        xml_docs: list[str] = list(results[1:])  # type: ignore[arg-type]

        candidates: list[CandidateStory] = []
        seen_urls: set[str] = set()

        # Prioritize trending community-vetted AI/tech papers from Hugging Face Daily Papers first
        for paper in hf_papers:
            if paper.url not in seen_urls:
                seen_urls.add(paper.url)
                candidates.append(paper)

        # Blend in freshest direct arXiv releases across AI, ML, NLP, Vision, SE, and Robotics
        per_feed_limit = max(2, limit // 2)
        for xml_text in xml_docs:
            if not xml_text:
                continue
            for paper in parse_arxiv_feed(xml_text, limit=per_feed_limit):
                if paper.url not in seen_urls:
                    seen_urls.add(paper.url)
                    candidates.append(paper)

        if len(candidates) < max(3, limit // 2):
            fallback_xml = await _fetch_feed_xml(client, ARXIV_API_FALLBACK_URL)
            if fallback_xml:
                for paper in parse_arxiv_feed(fallback_xml, limit=limit * 2):
                    if paper.url not in seen_urls:
                        seen_urls.add(paper.url)
                        candidates.append(paper)

    return candidates[:limit]
