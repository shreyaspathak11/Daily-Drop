import logging

from app.config.constants import EDITORIAL_RECENT_LOOKBACK_HOURS
from app.config.settings import Settings
from app.models.crawler import CandidateStory
from app.models.editorial import (
    EditorialFilterSummary,
    FilterDraftsRequest,
    FilterDraftsResponse,
)
from app.services.editorial_filter_service import EditorialFilterService
from app.services.supabase_storage_service import SupabaseStorageService

logger = logging.getLogger("daily_drop.controller.editorial")


class EditorialController:
    """Runs the AI Editorial Filter Agent over pending draft drops in Supabase."""

    def __init__(
        self,
        settings: Settings,
        storage: SupabaseStorageService | None = None,
        editorial_filter: EditorialFilterService | None = None,
    ) -> None:
        self.storage = storage or SupabaseStorageService(settings)
        self.editorial_filter = editorial_filter or EditorialFilterService(settings)

    async def filter_pending_drafts(self, payload: FilterDraftsRequest) -> FilterDraftsResponse:
        drafts = await self.storage.get_pending_drafts(limit=payload.limit)
        if not drafts:
            return FilterDraftsResponse(
                dry_run=payload.dry_run,
                summary=EditorialFilterSummary(),
                rejected_drop_ids=[],
            )

        published_titles = await self.storage.get_recent_drop_titles(
            hours=EDITORIAL_RECENT_LOOKBACK_HOURS,
            limit=50,
            statuses=("published", "scheduled"),
        )

        candidates: list[CandidateStory] = []
        candidate_ids: list[str] = []
        for row in drafts:
            drop_id = str(row.get("id", "")).strip()
            if not drop_id:
                continue
            bullets = row.get("summary_bullets") or []
            snippet = " | ".join(str(b) for b in bullets if b) if isinstance(bullets, list) else ""
            candidates.append(
                CandidateStory(
                    title=str(row.get("title", "")).strip(),
                    url=str(row.get("url", "")).strip(),
                    source=row.get("source") or "rss",
                    raw_content=snippet,
                    score_hint=int(row.get("ai_priority_score") or 0),
                )
            )
            candidate_ids.append(drop_id)

        _, summary = await self.editorial_filter.filter_candidates(
            candidates,
            recent_titles=published_titles,
            candidate_ids=candidate_ids,
        )

        rejected_ids = [d.id for d in summary.decisions if not d.keep]
        if rejected_ids and not payload.dry_run:
            updated = await self.storage.reject_drops(rejected_ids)
            logger.info(
                "Editorial draft sweep rejected %s/%s drafts (duplicate=%s unnecessary=%s mixed_info=%s)",
                updated,
                summary.total_evaluated,
                summary.duplicate_count,
                summary.unnecessary_count,
                summary.mixed_info_count,
            )

        return FilterDraftsResponse(
            dry_run=payload.dry_run,
            summary=summary,
            rejected_drop_ids=rejected_ids,
        )
