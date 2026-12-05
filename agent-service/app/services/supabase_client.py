from datetime import datetime, timedelta, timezone
import uuid

import httpx

from app.config import Settings
from app.models.schemas import AgentLogEntry, AgentName, AgentStatus


class SupabaseStore:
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
        return {row["url"].strip().rstrip("/") for row in rows if row.get("url")}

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
        safe_name = (
            "tech_feeds" if agent_name == "web_news" else agent_name
        )
        headers = {**self.headers, "Prefer": "return=representation"}
        payload = {
            "id": run_id,
            "agent_name": safe_name,
            "status": "running",
            "stories_fetched": 0,
            "tokens_used": 0,
            "logs": [],
            "started_at": datetime.now(timezone.utc).isoformat(),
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
            payload["finished_at"] = datetime.now(timezone.utc).isoformat()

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
        now_iso = datetime.now(timezone.utc).isoformat()
        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.patch(
                f"{self.base_url}/drops",
                headers=headers,
                params={"status": "eq.scheduled"},
                json={"status": "published", "published_at": now_iso},
            )
            response.raise_for_status()
            return response.json()

    async def has_published_within_hours(self, hours: int = 23) -> bool:
        if not self.enabled:
            return False
        cutoff = (datetime.now(timezone.utc) - timedelta(hours=hours)).isoformat()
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
        """Hands-free 24h fallback: publish the top diverse AI-crawled drafts."""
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

            # Strictly prioritize newest crawled drafts first (by date hour bucket), then AI priority score
            candidates.sort(
                key=lambda row: (
                    str(row.get("created_at", ""))[:13],
                    int(row.get("ai_priority_score", 0)),
                    str(row.get("created_at", "")),
                ),
                reverse=True,
            )
            picked_ids: list[str] = []
            source_counts: dict[str, int] = {}

            # Guarantee at least 1 fresh AI/tech research paper is featured whenever available
            top_paper = next(
                (row for row in candidates if str(row.get("source", "")) == "arxiv"),
                None,
            )
            if top_paper and top_paper.get("id"):
                picked_ids.append(str(top_paper["id"]))
                source_counts["arxiv"] = 1

            # Guarantee at least 1 fresh Indian AI/tech story is featured whenever available
            india_keywords = (
                "india",
                "indiaai",
                "sarvam",
                "krutrim",
                "bharatgen",
                "bengaluru",
                "bangalore",
                "meity",
                "analyticsindiamag",
                "inc42",
                "medianama",
                "economictimes",
            )

            def _is_india_story(row: dict) -> bool:
                haystack = " ".join(
                    [
                        str(row.get("title", "")),
                        str(row.get("url", "")),
                        " ".join(str(t) for t in (row.get("tags") or [])),
                    ]
                ).lower()
                return any(kw in haystack for kw in india_keywords)

            top_india = next(
                (
                    row
                    for row in candidates
                    if str(row.get("id", "")) not in picked_ids and _is_india_story(row)
                ),
                None,
            )
            if top_india and top_india.get("id"):
                picked_ids.append(str(top_india["id"]))
                src = str(top_india.get("source", "rss"))
                source_counts[src] = source_counts.get(src, 0) + 1

            for row in candidates:
                row_id = str(row["id"])
                if row_id in picked_ids:
                    continue
                src = str(row.get("source", "rss"))
                if source_counts.get(src, 0) >= 2:
                    continue
                picked_ids.append(row_id)
                source_counts[src] = source_counts.get(src, 0) + 1
                if len(picked_ids) >= limit:
                    break

            if not picked_ids:
                picked_ids = [str(row["id"]) for row in candidates[:limit]]

            now_iso = datetime.now(timezone.utc).isoformat()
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
        self, briefing_type: str = "top_news"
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
        upload_url = f"{storage_root}/object/audio-briefings/{object_path.lstrip('/')}"
        headers = {
            "apikey": self.settings.supabase_service_role_key,
            "Authorization": f"Bearer {self.settings.supabase_service_role_key}",
            "Content-Type": "audio/mpeg",
            "x-upsert": "true",
        }
        async with httpx.AsyncClient(timeout=25.0) as client:
            response = await client.post(upload_url, headers=headers, content=mp3_bytes)
            response.raise_for_status()
        return f"{storage_root}/object/public/audio-briefings/{object_path.lstrip('/')}"

    async def save_audio_briefing(
        self,
        *,
        script_text: str,
        drop_ids: list[str],
        source_hash: str,
        provider_used: str,
        audio_url: str | None = None,
        voice_name: str = "en-US-AndrewNeural",
        word_timings: list[dict] | None = None,
        briefing_type: str = "top_news",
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

