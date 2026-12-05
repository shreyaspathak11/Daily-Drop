import asyncio
import re

import httpx

from app.fetchers.html_scraper import enrich_story_from_url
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
        preview_imgs = (post.get("preview") or {}).get("images") or []
        if preview_imgs:
            src_url = ((preview_imgs[0].get("source") or {}).get("url") or "").replace("&amp;", "&")
            if src_url.startswith("http"):
                image_url = src_url

        candidates.append(
            CandidateStory(
                title=f"[r/{subreddit}] {title}"[:200],
                url=target_url,
                source="reddit",
                raw_content=f"Reddit r/{subreddit} discussion ({score} upvotes, {comments} comments). {selftext[:1800]}".strip(),
                score_hint=max(60, min(500, score + comments * 2)),
                author=f"u/{author}",
                og_image_url=image_url,
            )
        )
        if len(candidates) >= limit:
            break

    return candidates


async def fetch_reddit_stories(limit: int = 5) -> list[CandidateStory]:
    async with httpx.AsyncClient(timeout=12.0, follow_redirects=True) as client:
        async def get_sub(sub: str) -> list[dict]:
            try:
                r = await client.get(
                    PULLPUSH_API,
                    params={
                        "subreddit": sub,
                        "sort": "desc",
                        "sort_type": "created_utc",
                        "size": 4,
                    },
                    headers={"User-Agent": "DailyDropNewsBot/1.0"},
                    timeout=10.0,
                )
                r.raise_for_status()
                return r.json().get("data", []) or []
            except Exception:
                return []

        groups = await asyncio.gather(*[get_sub(sub) for sub in SUBREDDITS])
        interleaved: list[dict] = []
        max_len = max((len(g) for g in groups), default=0)
        for idx in range(max_len):
            for group in groups:
                if idx < len(group):
                    interleaved.append(group[idx])

        candidates = parse_reddit_posts(interleaved, limit=limit)
        enriched = await asyncio.gather(
            *[
                enrich_story_from_url(
                    client,
                    story,
                    timeout=5.0,
                    image_only=True,
                    skip_domains=("reddit.com",),
                )
                for story in candidates
            ]
        )
        return list(enriched)
