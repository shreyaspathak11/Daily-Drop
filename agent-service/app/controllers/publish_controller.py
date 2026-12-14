import asyncio
import logging

from app.config.settings import Settings
from app.controllers.audio_controller import AudioController
from app.controllers.editorial_controller import EditorialController
from app.models.editorial import FilterDraftsRequest
from app.models.publish import PublishScheduledResponse
from app.services.push_notification_service import PushNotificationService
from app.services.supabase_storage_service import SupabaseStorageService

logger = logging.getLogger("daily_drop.controller.publish")

_EDITORIAL_SWEEP_TIMEOUT_SECONDS = 15.0
_AUDIO_BRIEFING_TIMEOUT_SECONDS = 24.0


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

    async def _sync_top_briefing_bounded(self) -> None:
        try:
            briefing = await asyncio.wait_for(
                self.audio_controller.get_or_generate_top_briefing(force=False),
                timeout=_AUDIO_BRIEFING_TIMEOUT_SECONDS,
            )
            logger.info(
                "Top briefing synced: provider=%s audio=%s words=%s",
                briefing.provider_used,
                bool(briefing.audio_url),
                len(briefing.word_timings),
            )
        except TimeoutError:
            logger.warning(
                "Top briefing sync timed out after %ss; continuing publish response",
                _AUDIO_BRIEFING_TIMEOUT_SECONDS,
            )
        except Exception as exc:
            logger.warning("Top briefing refresh skipped: %s", exc)

    async def publish_scheduled(self) -> PublishScheduledResponse:
        schedule_cfg = await self.storage.get_automation_settings() or {}
        batch_size = max(1, min(10, int(schedule_cfg.get("publish_batch_size") or 5)))
        publish_mode = str(schedule_cfg.get("publish_mode") or "interval")
        interval_hours = max(1, int(schedule_cfg.get("publish_interval_hours") or 4))
        idle_hours = 1 if publish_mode == "fixed_times" else max(1, interval_hours - 1)

        published_rows = await self.storage.publish_scheduled_drops()

        if not published_rows and not await self.storage.has_published_within_hours(idle_hours):
            logger.info(
                "No scheduled drops found and feed idle >%sh; running editorial sweep + auto-pilot (batch=%s)",
                idle_hours,
                batch_size,
            )
            try:
                await asyncio.wait_for(
                    self.editorial_controller.filter_pending_drafts(
                        FilterDraftsRequest(limit=30, dry_run=False)
                    ),
                    timeout=_EDITORIAL_SWEEP_TIMEOUT_SECONDS,
                )
            except TimeoutError:
                logger.warning(
                    "Editorial sweep timed out after %ss; continuing auto-publish",
                    _EDITORIAL_SWEEP_TIMEOUT_SECONDS,
                )
            except Exception as exc:
                logger.warning("Editorial sweep skipped before auto-publish: %s", exc)
            published_rows = await self.storage.auto_publish_top_drafts(limit=batch_size)

        drop_ids = [str(row["id"]) for row in published_rows if row.get("id")]
        if drop_ids:
            await self.storage.mark_automation_job_ran("publish")
        logger.info("Publish pass complete: published=%s drops", len(drop_ids))

        # Run daily audio briefing sync and PWA push webhook concurrently so the request stays fast.
        _, push_notified = await asyncio.gather(
            self._sync_top_briefing_bounded(),
            self.push_service.broadcast_new_drops(drop_ids),
        )
        return PublishScheduledResponse(
            published_count=len(drop_ids),
            drop_ids=drop_ids,
            push_notified=push_notified,
        )
