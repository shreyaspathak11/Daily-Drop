import asyncio
import html
import re
from urllib.parse import urljoin

from bs4 import BeautifulSoup
import feedparser
import httpx

from app.models.schemas import CandidateStory

AI_AND_TECH_FEEDS: tuple[tuple[str, str], ...] = (
    ("OpenAI", "https://openai.com/news/rss.xml"),
    ("Google DeepMind", "https://deepmind.google/blog/rss.xml"),
    ("Hugging Face", "https://huggingface.co/blog/feed.xml"),
    ("TechCrunch AI", "https://techcrunch.com/category/artificial-intelligence/feed/"),
    ("The Verge AI", "https://www.theverge.com/rss/ai-artificial-intelligence/index.xml"),
    ("MIT Tech Review", "https://www.technologyreview.com/topic/artificial-intelligence/feed"),
    ("Cloudflare", "https://blog.cloudflare.com/rss/"),
    ("Simon Willison", "https://simonwillison.net/atom/everything/"),
)


def _strip_html(text: str) -> str:
    unescaped = html.unescape(text or "")
    cleaned = re.sub(r"<[^>]+>", " ", unescaped)
    cleaned = re.sub(r"\[(?:…|\.\.\.|&#\d+;)\]", "", cleaned)
    return re.sub(r"\s+", " ", cleaned).strip()


def _extract_entry_image(entry: object) -> str | None:
    media_content = getattr(entry, "media_content", None) or []
    for media in media_content:
        url = media.get("url") if isinstance(media, dict) else None
        if url and str(url).startswith("http"):
            return str(url)

    media_thumb = getattr(entry, "media_thumbnail", None) or []
    for thumb in media_thumb:
        url = thumb.get("url") if isinstance(thumb, dict) else None
        if url and str(url).startswith("http"):
            return str(url)

    enclosures = getattr(entry, "enclosures", None) or []
    for enc in enclosures:
        href = enc.get("href") or enc.get("url") if isinstance(enc, dict) else None
        if href and str(href).startswith("http"):
            return str(href)

    # Check inline <img> inside HTML summary/content
    raw_html = str(getattr(entry, "summary", "") or "")
    content_list = getattr(entry, "content", None) or []
    if content_list and isinstance(content_list[0], dict):
        raw_html = f"{raw_html} {content_list[0].get('value', '')}"
    match = re.search(r'<img[^>]+src=["\'](https?://[^"\']+)["\']', raw_html, flags=re.IGNORECASE)
    if match:
        return match.group(1)

    return None


def parse_tech_rss_feed(
    xml_text: str, publisher_name: str, limit: int = 3
) -> list[CandidateStory]:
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

        image_url = _extract_entry_image(entry)
        candidates.append(
            CandidateStory(
                title=title[:200],
                url=url,
                source="rss",
                raw_content=f"[{publisher_name}] {summary[:2200] or title}",
                score_hint=240 if publisher_name in ("OpenAI", "Google DeepMind", "Hugging Face") else 185,
                author=publisher_name,
                og_image_url=image_url,
                published_hint=getattr(entry, "published", None),
            )
        )
        if len(candidates) >= limit:
            break

    return candidates


async def _enrich_article_body_and_image(
    client: httpx.AsyncClient, story: CandidateStory
) -> CandidateStory:
    try:
        response = await client.get(
            story.url,
            headers={"User-Agent": "DailyDropBot/1.0 (+https://dailydrop.dev)"},
            timeout=6.5,
            follow_redirects=True,
        )
        if not response.is_success or "text/html" not in response.headers.get("content-type", ""):
            return story

        soup = BeautifulSoup(response.text[:150000], "html.parser")
        for tag in soup(["script", "style", "nav", "footer", "noscript", "svg"]):
            tag.decompose()

        if not story.og_image_url:
            og = soup.find("meta", attrs={"property": "og:image"}) or soup.find(
                "meta", attrs={"name": "twitter:image"}
            )
            if og and og.get("content"):
                story.og_image_url = urljoin(story.url, str(og.get("content")).strip())

        meta_desc = soup.find("meta", attrs={"name": "description"}) or soup.find(
            "meta", attrs={"property": "og:description"}
        )
        paragraphs = [
            re.sub(r"\s+", " ", p.get_text(" ", strip=True))
            for p in soup.find_all("p")
        ]
        good_paragraphs = [
            p for p in paragraphs if 55 <= len(p) <= 500 and "cookie" not in p.lower()
        ][:8]

        parts: list[str] = []
        if meta_desc and meta_desc.get("content"):
            parts.append(html.unescape(str(meta_desc.get("content")).strip()))
        parts.extend(good_paragraphs)
        if parts:
            story.raw_content = f"{' '.join(parts)[:2800]}\n{story.raw_content[:400]}"
    except Exception:
        pass
    return story


async def fetch_tech_feed_stories(limit: int = 8) -> list[CandidateStory]:
    async with httpx.AsyncClient(timeout=12.0, follow_redirects=True) as client:
        async def load_single(name: str, url: str) -> list[CandidateStory]:
            try:
                resp = await client.get(
                    url,
                    headers={"User-Agent": "DailyDropNewsBot/1.0 (+https://dailydrop.dev)"},
                )
                resp.raise_for_status()
                return parse_tech_rss_feed(resp.text, publisher_name=name, limit=2)
            except Exception:
                return []

        buckets = await asyncio.gather(
            *[load_single(name, url) for name, url in AI_AND_TECH_FEEDS]
        )

        # Interleave feeds so every major AI lab & newsroom gets represented
        interleaved: list[CandidateStory] = []
        seen_urls: set[str] = set()
        max_len = max((len(b) for b in buckets), default=0)
        for idx in range(max_len):
            for bucket in buckets:
                if idx < len(bucket):
                    story = bucket[idx]
                    key = story.url.rstrip("/")
                    if key not in seen_urls:
                        seen_urls.add(key)
                        interleaved.append(story)

        selected = interleaved[:limit]
        enriched = await asyncio.gather(
            *[_enrich_article_body_and_image(client, story) for story in selected]
        )
        return list(enriched)

