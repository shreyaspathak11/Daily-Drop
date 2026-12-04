from datetime import datetime, timedelta, timezone

import httpx

from app.models.schemas import CandidateStory

GITHUB_SEARCH_URL = "https://api.github.com/search/repositories"


def parse_github_search_payload(payload: dict, limit: int = 6) -> list[CandidateStory]:
    items = payload.get("items") or []
    candidates: list[CandidateStory] = []

    for repo in items:
        full_name = (repo.get("full_name") or "").strip()
        html_url = (repo.get("html_url") or "").strip()
        description = (repo.get("description") or "").strip()
        language = (repo.get("language") or "Software").strip()
        stars = int(repo.get("stargazers_count") or 0)
        forks = int(repo.get("forks_count") or 0)
        topics = repo.get("topics") or []
        avatar = f"https://opengraph.githubassets.com/1/{full_name}"

        if not full_name or not html_url:
            continue

        title = f"{full_name}: {description[:75]}" if description else full_name
        topic_text = f" Key topics: {', '.join(topics[:5])}." if topics else ""
        raw_content = (
            f"{description or f'Open-source {language} project {full_name}.'} "
            f"Written in {language} with {stars:,} GitHub stars and {forks:,} forks."
            f"{topic_text}"
        )

        candidates.append(
            CandidateStory(
                title=title,
                url=html_url,
                source="github",
                raw_content=raw_content,
                score_hint=min(1000, stars),
                author=(repo.get("owner") or {}).get("login"),
                og_image_url=avatar,
            )
        )
        if len(candidates) >= limit:
            break

    return candidates


async def fetch_gitradar_repos(limit: int = 6, github_token: str = "") -> list[CandidateStory]:
    created_since = (datetime.now(timezone.utc) - timedelta(days=30)).strftime("%Y-%m-%d")
    query = f"(ai OR llm OR agent OR devtools OR rust OR typescript) created:>{created_since} stars:>100"
    headers = {
        "Accept": "application/vnd.github+json",
        "User-Agent": "DailyDrop-GitRadar/1.0",
    }
    if github_token:
        headers["Authorization"] = f"Bearer {github_token}"

    params = {
        "q": query,
        "sort": "stars",
        "order": "desc",
        "per_page": min(20, max(limit, 8)),
    }

    async with httpx.AsyncClient(timeout=20.0) as client:
        response = await client.get(GITHUB_SEARCH_URL, headers=headers, params=params)
        if response.status_code == 403:
            # Rate limited without token; retry simpler query or return gracefully
            return []
        response.raise_for_status()
        payload = response.json()

    return parse_github_search_payload(payload, limit=limit)
