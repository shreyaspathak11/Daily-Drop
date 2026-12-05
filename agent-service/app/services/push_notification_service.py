import logging

import httpx

from app.config.settings import Settings

logger = logging.getLogger("daily_drop.push")


class PushNotificationService:
    """Notifies the Daily Drop Web PWA broadcast webhook after new drops are published."""

    def __init__(self, settings: Settings) -> None:
        self.web_app_url = settings.web_app_url.rstrip("/")
        self.admin_api_key = settings.admin_api_key

    async def broadcast_new_drops(self, drop_ids: list[str]) -> bool:
        if not drop_ids or not self.web_app_url:
            return False

        webhook_url = f"{self.web_app_url}/api/push/broadcast"
        try:
            async with httpx.AsyncClient(timeout=10.0) as client:
                response = await client.post(
                    webhook_url,
                    headers={"X-ADMIN-API-KEY": self.admin_api_key},
                    json={
                        "title": "Daily Drop is live!",
                        "body": f"{len(drop_ids)} curated AI & tech drops are ready.",
                        "url": "/",
                        "drop_ids": drop_ids,
                    },
                )
                logger.info("Push webhook status=%s url=%s", response.status_code, webhook_url)
                return response.is_success
        except httpx.HTTPError as exc:
            logger.warning("Push webhook failed: %s", exc)
            return False
