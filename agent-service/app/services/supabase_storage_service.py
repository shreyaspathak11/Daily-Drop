from datetime import UTC, datetime, timedelta
import uuid

import httpx

from app.config.constants import (
    AUDIO_STORAGE_BUCKET,
    DEFAULT_ANCHOR_VOICE,
    DEFAULT_BRIEFING_TYPE,
    EDITORIAL_PUBLISH_DEDUP_HOURS,
    EDITORIAL_RECENT_LOOKBACK_HOURS,
)
from app.config.settings import Settings
from app.models.common import AgentName, AgentStatus
from app.models.crawler import AgentLogEntry
from app.utils.content_filters import is_india_ai_story
from app.utils.story_similarity import is_similar_headline
from app.utils.url_utils import normalize_url


class SupabaseStorageService:
    """Handles all Supabase PostgREST database operations and audio MP3 Storage uploads."""

    def __init__(self, settings: Settings) -> None:
        self.settings = settings
        self.enabled = settings.is_supabase_configured
        self.base_url = f"{settings.supabase_url.rstrip('/')}/rest/v1" if self.enabled else ""
        self.headers = (
            {
                "apikey": settings.supabase_service_role_key,
                "Authorization": f"Bearer {settings.supabase_service_role_key}",
                "Content-Type": "application/json",
            }
            if self.enabled
            else {}
        )

    async def get_existing_urls(self) -> set[str]:
        if not self.enabled:
            return set()
        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.get(
                f"{self.base_url}/drops",
                headers=self.headers,
                params={"select": "url"},
            )
            response.raise_for_status()
            rows = response.json()
        return {normalize_url(row["url"]) for row in rows if row.get("url")}

    async def get_recent_drop_titles(
        self,
        *,
        hours: int = EDITORIAL_RECENT_LOOKBACK_HOURS,
        limit: int = 60,
        statuses: tuple[str, ...] = ("draft", "scheduled", "published"),
    ) -> list[str]:
        if not self.enabled:
            return []
        cutoff = (datetime.now(UTC) - timedelta(hours=hours)).isoformat()
        status_filter = f"in.({','.join(statuses)})"
        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.get(
                f"{self.base_url}/drops",
                headers=self.headers,
                params={
                    "select": "title",
                    "status": status_filter,
                    "created_at": f"gte.{cutoff}",
                    "order": "created_at.desc",
                    "limit": str(limit),
                },
            )
            response.raise_for_status()
            rows = response.json()
        return [str(row["title"]).strip() for row in rows if row.get("title")]

    async def get_pending_drafts(self, limit: int = 30) -> list[dict]:
        if not self.enabled:
            return []
        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.get(
                f"{self.base_url}/drops",
                headers=self.headers,
                params={
                    "select": "id,title,url,source,summary_bullets,ai_priority_score,created_at",
                    "status": "eq.draft",
                    "source": "neq.friend",
                    "order": "created_at.desc",
                    "limit": str(limit),
                },
            )
            response.raise_for_status()
            return response.json()

    async def reject_drops(self, drop_ids: list[str]) -> int:
        if not self.enabled or not drop_ids:
            return 0
        headers = {**self.headers, "Prefer": "return=representation"}
        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.patch(
                f"{self.base_url}/drops",
                headers=headers,
                params={"id": f"in.({','.join(drop_ids)})"},
                json={"status": "rejected"},
            )
            response.raise_for_status()
            return len(response.json())

    async def insert_drop(self, payload: dict) -> dict | None:
        if not self.enabled:
            return {"id": str(uuid.uuid4()), **payload}
        headers = {**self.headers, "Prefer": "return=representation,resolution=ignore-duplicates"}
        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.post(
                f"{self.base_url}/drops",
                headers=headers,
                json=payload,
            )
            response.raise_for_status()
            rows = response.json()
        return rows[0] if rows else None

    async def create_agent_run(self, agent_name: AgentName) -> str:
        run_id = str(uuid.uuid4())
        if not self.enabled:
            return run_id
        safe_name = "tech_feeds" if agent_name == "web_news" else agent_name
        headers = {**self.headers, "Prefer": "return=representation"}
        payload = {
            "id": run_id,
            "agent_name": safe_name,
            "status": "running",
            "stories_fetched": 0,
            "tokens_used": 0,
            "logs": [],
            "started_at": datetime.now(UTC).isoformat(),
        }
        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.post(
                f"{self.base_url}/agent_runs",
                headers=headers,
                json=payload,
            )
            response.raise_for_status()
        return run_id

    async def update_agent_run(
        self,
        run_id: str,
        status: AgentStatus,
        stories_fetched: int,
        tokens_used: int,
        logs: list[AgentLogEntry],
        finished: bool = False,
    ) -> None:
        if not self.enabled:
            return
        payload: dict = {
            "status": status,
            "stories_fetched": stories_fetched,
            "tokens_used": tokens_used,
            "logs": [entry.model_dump() for entry in logs],
        }
        if finished:
            payload["finished_at"] = datetime.now(UTC).isoformat()

        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.patch(
                f"{self.base_url}/agent_runs",
                headers=self.headers,
                params={"id": f"eq.{run_id}"},
                json=payload,
            )
            response.raise_for_status()

    async def publish_scheduled_drops(self) -> list[dict]:
        if not self.enabled:
            return []
        headers = {**self.headers, "Prefer": "return=representation"}
        now_iso = datetime.now(UTC).isoformat()
        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.patch(
                f"{self.base_url}/drops",
                headers=headers,
                params={"status": "eq.scheduled"},
                json={"status": "published", "published_at": now_iso},
            )
            response.raise_for_status()
            return response.json()

    async def has_published_within_hours(self, hours: int = 3) -> bool:
        if not self.enabled:
            return False
        cutoff = (datetime.now(UTC) - timedelta(hours=hours)).isoformat()
        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.get(
                f"{self.base_url}/drops",
                headers=self.headers,
                params={
                    "select": "id",
                    "status": "eq.published",
                    "published_at": f"gte.{cutoff}",
                    "limit": "1",
                },
            )
            response.raise_for_status()
            return len(response.json()) > 0

    async def auto_publish_top_drafts(self, limit: int = 5) -> list[dict]:
        """Auto-publishes a diverse batch prioritizing global tech & Indian tech/AI, capping arXiv at 1."""
        if not self.enabled:
            return []
        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.get(
                f"{self.base_url}/drops",
                headers=self.headers,
                params={
                    "select": "id,source,title,url,tags,ai_priority_score,created_at",
                    "status": "eq.draft",
                    "source": "neq.friend",
                    "order": "created_at.desc,ai_priority_score.desc",
                    "limit": "30",
                },
            )
            response.raise_for_status()
            candidates = response.json()
            if not candidates:
                return []

            candidates.sort(
                key=lambda row: (
                    str(row.get("created_at", ""))[:13],
                    int(row.get("ai_priority_score", 0)),
                    str(row.get("created_at", "")),
                ),
                reverse=True,
            )

            recent_published_titles = await self.get_recent_drop_titles(
                hours=EDITORIAL_PUBLISH_DEDUP_HOURS,
                limit=50,
                statuses=("published", "scheduled"),
            )
            picked_ids: list[str] = []
            picked_titles: list[str] = list(recent_published_titles)
            source_counts: dict[str, int] = {}

            def _is_unique_topic(row: dict) -> bool:
                title = str(row.get("title", "")).strip()
                if not title:
                    return False
                return not any(is_similar_headline(title, seen) for seen in picked_titles)

            top_global_tech = next(
                (
                    r
                    for r in candidates
                    if str(r.get("source", "")) in ("rss", "anthropic")
                    and not is_india_ai_story(r)
                    and _is_unique_topic(r)
                ),
                None,
            )
            if top_global_tech and top_global_tech.get("id"):
                picked_ids.append(str(top_global_tech["id"]))
                picked_titles.append(str(top_global_tech.get("title", "")))
                src = str(top_global_tech.get("source", "rss"))
                source_counts[src] = source_counts.get(src, 0) + 1

            top_india = next(
                (
                    r
                    for r in candidates
                    if str(r.get("id", "")) not in picked_ids
                    and is_india_ai_story(r)
                    and _is_unique_topic(r)
                ),
                None,
            )
            if top_india and top_india.get("id"):
                picked_ids.append(str(top_india["id"]))
                picked_titles.append(str(top_india.get("title", "")))
                src = str(top_india.get("source", "rss"))
                source_counts[src] = source_counts.get(src, 0) + 1

            # Include at most 1 breakthrough research paper (only if high priority >= 85).
            top_paper = next(
                (
                    r
                    for r in candidates
                    if str(r.get("id", "")) not in picked_ids
                    and str(r.get("source", "")) == "arxiv"
                    and int(r.get("ai_priority_score") or 0) >= 85
                    and _is_unique_topic(r)
                ),
                None,
            )
            if top_paper and top_paper.get("id"):
                picked_ids.append(str(top_paper["id"]))
                picked_titles.append(str(top_paper.get("title", "")))
                source_counts["arxiv"] = 1

            # Fill remaining slots prioritizing global tech/press (up to 4) and capping arXiv at 1.
            for row in candidates:
                row_id = str(row["id"])
                if row_id in picked_ids or not _is_unique_topic(row):
                    continue
                src = str(row.get("source", "rss"))
                max_for_source = 1 if src == "arxiv" else 4 if src == "rss" else 2
                if source_counts.get(src, 0) >= max_for_source:
                    continue
                picked_ids.append(row_id)
                picked_titles.append(str(row.get("title", "")))
                source_counts[src] = source_counts.get(src, 0) + 1
                if len(picked_ids) >= limit:
                    break

            if not picked_ids:
                picked_ids = [str(row["id"]) for row in candidates if _is_unique_topic(row)][:limit]
            if not picked_ids:
                return []

            now_iso = datetime.now(UTC).isoformat()
            headers = {**self.headers, "Prefer": "return=representation"}
            patch = await client.patch(
                f"{self.base_url}/drops",
                headers=headers,
                params={"id": f"in.({','.join(picked_ids)})"},
                json={"status": "published", "published_at": now_iso},
            )
            patch.raise_for_status()
            return patch.json()

    async def get_latest_published_drops(self, limit: int = 5) -> list[dict]:
        if not self.enabled:
            return []
        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.get(
                f"{self.base_url}/drops",
                headers=self.headers,
                params={
                    "select": "id,title,source,summary_bullets,published_at,created_at",
                    "status": "eq.published",
                    "order": "published_at.desc.nullslast,created_at.desc",
                    "limit": str(limit),
                },
            )
            response.raise_for_status()
            return response.json()

    async def get_latest_audio_briefing(
        self,
        briefing_type: str = DEFAULT_BRIEFING_TYPE,
    ) -> dict | None:
        if not self.enabled:
            return None
        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.get(
                f"{self.base_url}/audio_briefings",
                headers=self.headers,
                params={
                    "select": "id,briefing_type,script_text,drop_ids,source_hash,provider_used,audio_url,voice_name,word_timings,created_at",
                    "briefing_type": f"eq.{briefing_type}",
                    "order": "created_at.desc",
                    "limit": "1",
                },
            )
            response.raise_for_status()
            rows = response.json()
            return rows[0] if rows else None

    async def upload_audio_mp3(self, object_path: str, mp3_bytes: bytes) -> str | None:
        if not self.enabled or not mp3_bytes:
            return None
        storage_root = f"{self.settings.supabase_url.rstrip('/')}/storage/v1"
        clean_path = object_path.lstrip("/")
        upload_url = f"{storage_root}/object/{AUDIO_STORAGE_BUCKET}/{clean_path}"
        headers = {
            "apikey": self.settings.supabase_service_role_key,
            "Authorization": f"Bearer {self.settings.supabase_service_role_key}",
            "Content-Type": "audio/mpeg",
            "x-upsert": "true",
        }
        async with httpx.AsyncClient(timeout=25.0) as client:
            response = await client.post(upload_url, headers=headers, content=mp3_bytes)
            response.raise_for_status()
        return f"{storage_root}/object/public/{AUDIO_STORAGE_BUCKET}/{clean_path}"

    async def save_audio_briefing(
        self,
        *,
        script_text: str,
        drop_ids: list[str],
        source_hash: str,
        provider_used: str,
        audio_url: str | None = None,
        voice_name: str = DEFAULT_ANCHOR_VOICE,
        word_timings: list[dict] | None = None,
        briefing_type: str = DEFAULT_BRIEFING_TYPE,
    ) -> dict | None:
        if not self.enabled:
            return None
        headers = {**self.headers, "Prefer": "return=representation"}
        payload = {
            "briefing_type": briefing_type,
            "script_text": script_text,
            "drop_ids": drop_ids,
            "source_hash": source_hash,
            "provider_used": provider_used,
            "audio_url": audio_url,
            "voice_name": voice_name,
            "word_timings": word_timings or [],
        }
        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.post(
                f"{self.base_url}/audio_briefings",
                headers=headers,
                json=payload,
            )
            response.raise_for_status()
            rows = response.json()
            return rows[0] if rows else None

    async def get_automation_settings(self) -> dict | None:
        if not self.enabled:
            return None
        try:
            async with httpx.AsyncClient(timeout=10.0) as client:
                response = await client.get(
                    f"{self.base_url}/automation_settings",
                    headers=self.headers,
                    params={"select": "*", "id": "eq.default", "limit": "1"},
                )
                response.raise_for_status()
                rows = response.json()
                return rows[0] if rows else None
        except Exception:
            return None

    async def mark_automation_job_ran(self, job: str) -> str:
        now_iso = datetime.now(UTC).isoformat()
        if not self.enabled:
            return now_iso
        column = "last_fetch_at" if job == "fetch" else "last_publish_at"
        try:
            async with httpx.AsyncClient(timeout=10.0) as client:
                response = await client.patch(
                    f"{self.base_url}/automation_settings",
                    headers=self.headers,
                    params={"id": "eq.default"},
                    json={column: now_iso, "updated_at": now_iso},
                )
                response.raise_for_status()
        except Exception:
            pass
        return now_iso

    async def get_daily_game(self, edition_date: str) -> dict | None:
        if not self.enabled:
            return None
        try:
            async with httpx.AsyncClient(timeout=10.0) as client:
                response = await client.get(
                    f"{self.base_url}/daily_drop_games",
                    headers=self.headers,
                    params={
                        "select": "id,edition_date,title,drop_ids,rounds,provider_used,created_at",
                        "edition_date": f"eq.{edition_date}",
                        "limit": "1",
                    },
                )
                response.raise_for_status()
                rows = response.json()
                return rows[0] if rows else None
        except Exception:
            return None

    async def save_daily_game(
        self,
        *,
        edition_date: str,
        title: str,
        drop_ids: list[str],
        rounds: list[dict],
        provider_used: str,
    ) -> dict | None:
        if not self.enabled:
            return None
        headers = {
            **self.headers,
            "Prefer": "resolution=merge-duplicates,return=representation",
        }
        payload = {
            "edition_date": edition_date,
            "title": title,
            "drop_ids": drop_ids,
            "rounds": rounds,
            "provider_used": provider_used,
        }
        try:
            async with httpx.AsyncClient(timeout=12.0) as client:
                response = await client.post(
                    f"{self.base_url}/daily_drop_games",
                    headers=headers,
                    params={"on_conflict": "edition_date"},
                    json=payload,
                )
                response.raise_for_status()
                rows = response.json()
                return rows[0] if rows else None
        except Exception:
            return None
