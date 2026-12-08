import logging

from app.config.settings import Settings
from app.controllers.audio_controller import AudioController
from app.controllers.editorial_controller import EditorialController
from app.models.editorial import FilterDraftsRequest
from app.models.publish import PublishScheduledResponse
from app.services.push_notification_service import PushNotificationService
from app.services.supabase_storage_service import SupabaseStorageService

logger = logging.getLogger("daily_drop.controller.publish")


class PublishController:
    """Publishes scheduled drops (or 3h auto-pilot drafts), refreshes Top 5 audio, and notifies PWA push."""

    def __init__(
        self,
        settings: Settings,
        storage: SupabaseStorageService | None = None,
        audio_controller: AudioController | None = None,
        push_service: PushNotificationService | None = None,
        editorial_controller: EditorialController | None = None,
    ) -> None:
        self.storage = storage or SupabaseStorageService(settings)
        self.audio_controller = audio_controller or AudioController(settings, storage=self.storage)
        self.push_service = push_service or PushNotificationService(settings)
        self.editorial_controller = editorial_controller or EditorialController(
            settings,
            storage=self.storage,
        )

    async def publish_scheduled(self) -> PublishScheduledResponse:
        published_rows = await self.storage.publish_scheduled_drops()

        if not published_rows and not await self.storage.has_published_within_hours(3):
            logger.info(
                "No scheduled drops found and feed idle >3h; running editorial sweep + auto-pilot"
            )
            try:
                await self.editorial_controller.filter_pending_drafts(
                    FilterDraftsRequest(limit=30, dry_run=False)
                )
            except Exception as exc:
                logger.warning("Editorial sweep skipped before auto-publish: %s", exc)
            published_rows = await self.storage.auto_publish_top_drafts(limit=5)

        drop_ids = [str(row["id"]) for row in published_rows if row.get("id")]
        logger.info("Publish pass complete: published=%s drops", len(drop_ids))

        try:
            briefing = await self.audio_controller.get_or_generate_top_briefing(force=False)
            logger.info(
                "Top briefing synced: provider=%s audio=%s words=%s",
                briefing.provider_used,
                bool(briefing.audio_url),
                len(briefing.word_timings),
            )
        except Exception as exc:
            logger.warning("Top briefing refresh skipped: %s", exc)

        push_notified = await self.push_service.broadcast_new_drops(drop_ids)
        return PublishScheduledResponse(
            published_count=len(drop_ids),
            drop_ids=drop_ids,
            push_notified=push_notified,
        )
