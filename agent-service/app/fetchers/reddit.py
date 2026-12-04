import asyncio
import re
from urllib.parse import urljoin

from bs4 import BeautifulSoup
import httpx

from app.models.schemas import CandidateStory

SUBREDDITS = (
    "LocalLLaMA",
    "MachineLearning",
    "ClaudeAI",
    "artificial",
    "OpenAI",
    "programming",
)

PULLPUSH_API = "https://api.pullpush.io/reddit/search/submission/"

LOW_SIGNAL_PATTERNS = re.compile(
    r"^(?:help|question|eli5|newbie|beginner|anyone else|is .* down|my farewell|rant)",
    flags=re.IGNORECASE,
)


def parse_reddit_posts(posts: list[dict], limit: int = 6) -> list[CandidateStory]:
    candidates: list[CandidateStory] = []
    seen_urls: set[str] = set()

    for raw in posts:
        post = raw.get("data", raw) if isinstance(raw, dict) else {}
        title = re.sub(r"\s+", " ", str(post.get("title") or "")).strip()
        if not title or len(title) < 18 or LOW_SIGNAL_PATTERNS.search(title):
            continue
        if post.get("stickied") or post.get("over_18"):
            continue

        subreddit = str(post.get("subreddit") or "artificial").strip()
        permalink = str(post.get("permalink") or "").strip()
        reddit_url = (
            f"https://www.reddit.com{permalink}"
            if permalink.startswith("/")
            else str(post.get("url") or "").strip()
        )
        external_url = str(post.get("url") or "").strip()
        target_url = (
            external_url
            if external_url.startswith("http") and "i.redd.it" not in external_url
            else reddit_url
        )

        if not target_url or target_url in seen_urls:
            continue
        seen_urls.add(target_url)

        selftext = re.sub(r"\s+", " ", str(post.get("selftext") or "")).strip()
        score = int(post.get("score") or 15)
        comments = int(post.get("num_comments") or 0)
        author = str(post.get("author") or "redditor")

        image_url: str | None = None
        thumb = str(post.get("thumbnail") or "").strip()
        if thumb.startswith("http"):
            image_url = thumb
        preview_imgs = ((post.get("preview") or {}).get("images") or [])
        if preview_imgs:
            src_url = ((preview_imgs[0].get("source") or {}).get("url") or "").replace("&amp;", "&")
            if src_url.startswith("http"):
                image_url = src_url

        raw_content = (
            f"Reddit r/{subreddit} discussion ({score} upvotes, {comments} comments). "
            f"{selftext[:1800]}"
        ).strip()

        candidates.append(
            CandidateStory(
                title=f"[r/{subreddit}] {title}"[:200],
                url=target_url,
                source="reddit",
                raw_content=raw_content,
                score_hint=max(60, min(500, score + comments * 2)),
                author=f"u/{author}",
                og_image_url=image_url,
            )
        )
        if len(candidates) >= limit:
            break

    return candidates


async def _enrich_external_image(
    client: httpx.AsyncClient, story: CandidateStory
) -> CandidateStory:
    if story.og_image_url or "reddit.com" in story.url:
        return story
    try:
        response = await client.get(
            story.url,
            headers={"User-Agent": "DailyDropBot/1.0 (+https://dailydrop.dev)"},
            timeout=5.0,
            follow_redirects=True,
        )
        if not response.is_success or "text/html" not in response.headers.get("content-type", ""):
            return story
        soup = BeautifulSoup(response.text[:100000], "html.parser")
        og = soup.find("meta", attrs={"property": "og:image"}) or soup.find(
            "meta", attrs={"name": "twitter:image"}
        )
        if og and og.get("content"):
            story.og_image_url = urljoin(story.url, str(og.get("content")).strip())
    except Exception:
        pass
    return story


async def _fetch_via_reddit_oauth(
    client: httpx.AsyncClient,
    client_id: str,
    client_secret: str,
    per_sub: int,
) -> list[dict]:
    token_resp = await client.post(
        "https://www.reddit.com/api/v1/access_token",
        auth=(client_id, client_secret),
        data={"grant_type": "client_credentials"},
        headers={"User-Agent": "python:com.dailydrop.news:v1.0"},
        timeout=10.0,
    )
    token_resp.raise_for_status()
    access_token = token_resp.json().get("access_token")
    if not access_token:
        return []

    headers = {
        "Authorization": f"Bearer {access_token}",
        "User-Agent": "python:com.dailydrop.news:v1.0",
    }

    async def get_sub(sub: str) -> list[dict]:
        try:
            r = await client.get(
                f"https://oauth.reddit.com/r/{sub}/hot",
                params={"limit": per_sub},
                headers=headers,
                timeout=10.0,
            )
            r.raise_for_status()
            return r.json().get("data", {}).get("children", [])
        except Exception:
            return []

    groups = await asyncio.gather(*[get_sub(sub) for sub in SUBREDDITS])
    return [post for group in groups for post in group]


async def _fetch_via_pullpush(client: httpx.AsyncClient, per_sub: int) -> list[dict]:
    async def get_sub(sub: str) -> list[dict]:
        try:
            r = await client.get(
                PULLPUSH_API,
                params={
                    "subreddit": sub,
                    "sort": "desc",
                    "sort_type": "created_utc",
                    "size": per_sub,
                },
                headers={"User-Agent": "DailyDropNewsBot/1.0"},
                timeout=10.0,
            )
            r.raise_for_status()
            return r.json().get("data", []) or []
        except Exception:
            return []

    groups = await asyncio.gather(*[get_sub(sub) for sub in SUBREDDITS])
    # Interleave subreddits so top results span multiple communities
    interleaved: list[dict] = []
    max_len = max((len(g) for g in groups), default=0)
    for idx in range(max_len):
        for group in groups:
            if idx < len(group):
                interleaved.append(group[idx])
    return interleaved


async def fetch_reddit_stories(
    limit: int = 5,
    reddit_client_id: str = "",
    reddit_client_secret: str = "",
) -> list[CandidateStory]:
    per_sub = 4
    async with httpx.AsyncClient(timeout=12.0, follow_redirects=True) as client:
        posts: list[dict] = []
        if reddit_client_id and reddit_client_secret:
            try:
                posts = await _fetch_via_reddit_oauth(
                    client, reddit_client_id, reddit_client_secret, per_sub
                )
            except Exception:
                posts = []

        if not posts:
            posts = await _fetch_via_pullpush(client, per_sub)

        candidates = parse_reddit_posts(posts, limit=limit)
        enriched = await asyncio.gather(
            *[_enrich_external_image(client, story) for story in candidates]
        )
        return list(enriched)

