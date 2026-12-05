import asyncio
import html
import re
from urllib.parse import urljoin

from bs4 import BeautifulSoup
import feedparser
import httpx

from app.config import Settings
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


def _clean_text(text: str) -> str:
    unescaped = html.unescape(text or "")
    cleaned = re.sub(r"<[^>]+>", " ", unescaped)
    cleaned = re.sub(r"\[(?:…|\.\.\.|&#\d+;)\]", "", cleaned)
    return re.sub(r"\s+", " ", cleaned).strip()


def parse_web_news_results(
    items: list[dict],
    provider_label: str,
    limit: int = 6,
) -> list[CandidateStory]:
    candidates: list[CandidateStory] = []
    seen_urls: set[str] = set()

    for item in items:
        title = _clean_text(str(item.get("title") or ""))
        url = str(item.get("url") or item.get("link") or "").strip()
        excerpts = item.get("excerpts")
        if isinstance(excerpts, list):
            snippet = " ".join(_clean_text(str(x)) for x in excerpts)
        else:
            snippet = _clean_text(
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
    data = resp.json()
    return parse_web_news_results(data.get("results") or [], "Parallel Search", limit=limit)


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
        data = resp.json()
        return parse_web_news_results(data.get("results") or [], label, limit=max_results)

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


async def _fetch_brave(client: httpx.AsyncClient, api_key: str, limit: int) -> list[CandidateStory]:
    resp = await client.get(
        "https://api.search.brave.com/res/v1/news/search",
        headers={
            "Accept": "application/json",
            "X-Subscription-Token": api_key,
        },
        params={"q": "AI OR IndiaAI OR OpenAI OR Anthropic OR Nvidia OR developer tools", "freshness": "pd", "count": limit},
        timeout=15.0,
    )
    resp.raise_for_status()
    data = resp.json()
    return parse_web_news_results(data.get("results") or [], "Brave News", limit=limit)


async def _fetch_currents(client: httpx.AsyncClient, api_key: str, limit: int) -> list[CandidateStory]:
    resp = await client.get(
        "https://api.currentsapi.services/v1/latest-news",
        params={"apiKey": api_key, "category": "technology", "language": "en"},
        timeout=15.0,
    )
    resp.raise_for_status()
    data = resp.json()
    return parse_web_news_results(data.get("news") or [], "Currents", limit=limit)


async def _fetch_breaking_press_rss(client: httpx.AsyncClient, limit: int) -> list[CandidateStory]:
    async def load_feed(name: str, url: str) -> list[CandidateStory]:
        try:
            r = await client.get(url, headers={"User-Agent": "DailyDropNewsBot/1.0"})
            r.raise_for_status()
            parsed = feedparser.parse(r.text)
            items: list[dict] = []
            for entry in parsed.entries[:4]:
                image = None
                media = getattr(entry, "media_content", None) or []
                if media and isinstance(media[0], dict):
                    image = media[0].get("url")
                thumb = getattr(entry, "media_thumbnail", None) or []
                if not image and thumb and isinstance(thumb[0], dict):
                    image = thumb[0].get("url")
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

    buckets = await asyncio.gather(
        *[load_feed(name, url) for name, url in BREAKING_TECH_FEEDS]
    )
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


async def _enrich_story(client: httpx.AsyncClient, story: CandidateStory) -> CandidateStory:
    if "news.google.com" in story.url:
        return story
    try:
        resp = await client.get(
            story.url,
            headers={"User-Agent": "DailyDropBot/1.0 (+https://dailydrop.dev)"},
            timeout=6.0,
            follow_redirects=True,
        )
        if not resp.is_success or "text/html" not in resp.headers.get("content-type", ""):
            return story
        soup = BeautifulSoup(resp.text[:140000], "html.parser")
        for tag in soup(["script", "style", "nav", "footer", "noscript", "svg"]):
            tag.decompose()

        if not story.og_image_url:
            og = soup.find("meta", attrs={"property": "og:image"}) or soup.find(
                "meta", attrs={"name": "twitter:image"}
            )
            if og and og.get("content"):
                story.og_image_url = urljoin(story.url, str(og.get("content")).strip())

        paragraphs = [
            _clean_text(p.get_text(" ", strip=True))
            for p in soup.find_all("p")
        ]
        good = [p for p in paragraphs if 55 <= len(p) <= 500 and "cookie" not in p.lower()][:7]
        if good:
            story.raw_content = f"{' '.join(good)[:2600]}\n{story.raw_content[:300]}"
    except Exception:
        pass
    return story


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

        if not stories and settings.brave_api_key:
            try:
                stories = await _fetch_brave(client, settings.brave_api_key, limit)
            except Exception:
                stories = []

        if not stories and settings.currents_api_key:
            try:
                stories = await _fetch_currents(client, settings.currents_api_key, limit)
            except Exception:
                stories = []

        if not stories:
            stories = await _fetch_breaking_press_rss(client, limit)

        enriched = await asyncio.gather(*[_enrich_story(client, s) for s in stories[:limit]])
        return list(enriched)
