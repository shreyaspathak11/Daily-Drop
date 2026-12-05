from datetime import datetime, timedelta, timezone

import httpx

from app.config.constants import GITHUB_SEARCH_REPOS_URL, GITRADAR_USER_AGENT
from app.models.crawler import CandidateStory


class GitRadarCrawlerService:
    """Discovers fast-rising open-source AI, agent, and developer tool repositories on GitHub."""

    def __init__(self, github_token: str = "") -> None:
        self.github_token = github_token

    def parse_payload(self, payload: dict, limit: int = 6) -> list[CandidateStory]:
        items = payload.get("items") or []
        candidates: list[CandidateStory] = []

        for repo in items:
            full_name = (repo.get("full_name") or "").strip()
            html_url = (repo.get("html_url") or "").strip()
            if not full_name or not html_url:
                continue

            description = (repo.get("description") or "").strip()
            language = (repo.get("language") or "Software").strip()
            stars = int(repo.get("stargazers_count") or 0)
            forks = int(repo.get("forks_count") or 0)
            topics = repo.get("topics") or []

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
                    og_image_url=f"https://opengraph.githubassets.com/1/{full_name}",
                )
            )
            if len(candidates) >= limit:
                break

        return candidates

    async def fetch(self, limit: int = 6) -> list[CandidateStory]:
        created_since = (datetime.now(timezone.utc) - timedelta(days=30)).strftime("%Y-%m-%d")
        query = f"(ai OR llm OR agent OR devtools OR rust OR typescript) created:>{created_since} stars:>100"
        headers = {
            "Accept": "application/vnd.github+json",
            "User-Agent": GITRADAR_USER_AGENT,
        }
        if self.github_token:
            headers["Authorization"] = f"Bearer {self.github_token}"

        params = {
            "q": query,
            "sort": "stars",
            "order": "desc",
            "per_page": min(20, max(limit, 8)),
        }

        async with httpx.AsyncClient(timeout=20.0) as client:
            response = await client.get(GITHUB_SEARCH_REPOS_URL, headers=headers, params=params)
            if response.status_code == 403:
                return []
            response.raise_for_status()
            payload = response.json()

        return self.parse_payload(payload, limit=limit)
