from datetime import datetime, timezone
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

