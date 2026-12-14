import logging

from app.config.settings import Settings
from app.models.schedule import (
    AutomationSettingsRecord,
    MarkScheduleRanResponse,
    ScheduleDueResponse,
    ScheduleJobName,
)
from app.services.schedule_evaluator_service import ScheduleEvaluatorService
from app.services.supabase_storage_service import SupabaseStorageService

logger = logging.getLogger("daily_drop.controller.schedule")


class ScheduleController:
    """Evaluates live admin-configured fetch/publish schedules and records job timestamps."""

    def __init__(
        self,
        settings: Settings,
        storage: SupabaseStorageService | None = None,
        evaluator: ScheduleEvaluatorService | None = None,
    ) -> None:
        self.storage = storage or SupabaseStorageService(settings)
        self.evaluator = evaluator or ScheduleEvaluatorService()

    async def check_due(self) -> ScheduleDueResponse:
        raw = await self.storage.get_automation_settings()
        config = AutomationSettingsRecord.model_validate(raw) if raw else AutomationSettingsRecord()
        result = self.evaluator.evaluate(config)
        logger.info(
            "Schedule check: fetch_due=%s (%s) publish_due=%s (%s)",
            result.fetch_due,
            result.fetch_reason,
            result.publish_due,
            result.publish_reason,
        )
        return result

    async def mark_ran(self, job: ScheduleJobName) -> MarkScheduleRanResponse:
        recorded_at = await self.storage.mark_automation_job_ran(job)
        logger.info("Marked automation job '%s' ran at %s", job, recorded_at)
        return MarkScheduleRanResponse(ok=True, job=job, recorded_at=recorded_at)
