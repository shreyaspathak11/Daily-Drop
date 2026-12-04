import asyncio
import re
from urllib.parse import urljoin

from bs4 import BeautifulSoup
import httpx

from app.models.schemas import CandidateStory

HN_BASE_URL = "https://hacker-news.firebaseio.com/v0"

TECH_KEYWORDS = (
    "ai",
    "llm",
    "gpt",
    "claude",
    "gemini",
    "llama",
    "deepseek",
    "openai",
    "anthropic",
    "agent",
    "machine learning",
    "neural",
    "transformer",
    "inference",
    "vllm",
    "cuda",
    "gpu",
    "compiler",
    "rust",
    "python",
    "typescript",
    "javascript",
    "next.js",
    "react",
    "postgres",
    "sqlite",
    "database",
    "kubernetes",
    "docker",
    "linux",
    "wasm",
    "webassembly",
    "devtools",
    "github",
    "git",
    "open source",
    "distributed",
    "systems",
    "kernel",
    "api",
    "benchmark",
    "vector",
    "cloud",
    "model",
    "code",
    "programming",
    "developer",
    "software",
    "web",
    "security",
    "browser",
)

KEYWORD_PATTERN = re.compile(
    r"\b(?:" + "|".join(re.escape(kw) for kw in TECH_KEYWORDS) + r")\b",
    flags=re.IGNORECASE,
)


def matches_tech_keywords(title: str) -> bool:
    return bool(KEYWORD_PATTERN.search(title or ""))


async def _fetch_item(client: httpx.AsyncClient, item_id: int) -> dict | None:
    try:
        response = await client.get(f"{HN_BASE_URL}/item/{item_id}.json")
        response.raise_for_status()
        return response.json()
    except httpx.HTTPError:
        return None


async def _enrich_article_snippet(
    client: httpx.AsyncClient, story: CandidateStory
) -> CandidateStory:
    try:
        response = await client.get(
            story.url,
            headers={"User-Agent": "DailyDropBot/1.0 (+https://dailydrop.dev)"},
            timeout=6.0,
            follow_redirects=True,
        )
        if not response.is_success or "text/html" not in response.headers.get("content-type", ""):
            return story

        soup = BeautifulSoup(response.text[:140000], "html.parser")
        for tag in soup(["script", "style", "nav", "footer", "noscript", "svg"]):
            tag.decompose()

        og_image = (
            soup.find("meta", attrs={"property": "og:image"})
            or soup.find("meta", attrs={"name": "twitter:image"})
            or soup.find("meta", attrs={"property": "twitter:image"})
        )
        if og_image and og_image.get("content"):
            story.og_image_url = urljoin(story.url, str(og_image.get("content")).strip())
        else:
            for img in soup.find_all("img", src=True):
                src = str(img.get("src", "")).strip()
                if not src or src.startswith("data:") or any(
                    skip in src.lower() for skip in ("icon", "logo", "avatar", "pixel", "badge", ".svg")
                ):
                    continue
                story.og_image_url = urljoin(story.url, src)
                break

        meta_desc = soup.find("meta", attrs={"name": "description"}) or soup.find(
            "meta", attrs={"property": "og:description"}
        )
        paragraphs = [
            re.sub(r"\s+", " ", p.get_text(" ", strip=True))
            for p in soup.find_all("p")
        ]
        good_paragraphs = [
            p for p in paragraphs if 50 <= len(p) <= 450 and "cookie" not in p.lower()
        ][:6]

        parts: list[str] = []
        if meta_desc and meta_desc.get("content"):
            parts.append(str(meta_desc.get("content")).strip())
        parts.extend(good_paragraphs)
        if parts:
            story.raw_content = f"{' '.join(parts)[:2400]}\n{story.raw_content}"
    except Exception:
        pass
    return story


async def fetch_hackernews_stories(limit: int = 6) -> list[CandidateStory]:
    async with httpx.AsyncClient(timeout=15.0) as client:
        top_resp, best_resp = await asyncio.gather(
            client.get(f"{HN_BASE_URL}/topstories.json"),
            client.get(f"{HN_BASE_URL}/beststories.json"),
        )
        top_resp.raise_for_status()
        best_resp.raise_for_status()

        combined_ids = list(
            dict.fromkeys((top_resp.json()[:35] or []) + (best_resp.json()[:20] or []))
        )
        items = await asyncio.gather(
            *[_fetch_item(client, item_id) for item_id in combined_ids]
        )

        candidates: list[CandidateStory] = []
        fallback_candidates: list[CandidateStory] = []

        for item in items:
            if not item or item.get("type") != "story" or item.get("dead") or item.get("deleted"):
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

        selected = candidates[:limit]
        enriched = await asyncio.gather(
            *[_enrich_article_snippet(client, story) for story in selected]
        )
        return list(enriched)
