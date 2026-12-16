from datetime import UTC, datetime, timedelta
import logging

from app.config.constants import DAILY_BRIEFING_UTC_OFFSET_HOURS
from app.config.settings import Settings
from app.models.game import DailyGameResponse, GameRound
from app.services.daily_game_service import DailyGameService
from app.services.supabase_storage_service import SupabaseStorageService

logger = logging.getLogger("daily_drop.controller.game")


class GameController:
    """Orchestrates once-per-day Catch the Drop game caching and generation."""

    def __init__(
        self,
        settings: Settings,
        storage: SupabaseStorageService | None = None,
        game_service: DailyGameService | None = None,
    ) -> None:
        self.storage = storage or SupabaseStorageService(settings)
        self.game_service = game_service or DailyGameService(settings)

    def _today_edition_date(self) -> str:
        local_now = datetime.now(UTC) + timedelta(hours=DAILY_BRIEFING_UTC_OFFSET_HOURS)
        return local_now.strftime("%Y-%m-%d")

    async def get_or_generate_today(self, *, force: bool = False) -> DailyGameResponse:
        edition_date = self._today_edition_date()

        if not force:
            cached = await self.storage.get_daily_game(edition_date)
            if cached and isinstance(cached.get("rounds"), list) and cached["rounds"]:
                rounds = [GameRound.model_validate(item) for item in cached["rounds"]]
                return DailyGameResponse(
                    edition_date=str(cached.get("edition_date") or edition_date),
                    title=str(cached.get("title") or "Catch the Drop"),
                    drop_ids=[str(d) for d in (cached.get("drop_ids") or [])],
                    rounds=rounds,
                    provider_used=str(cached.get("provider_used") or "cached"),
                    cached=True,
                )

        stories = await self.storage.get_recent_published_drops(limit=5)
        drop_ids = [str(s["id"]) for s in stories if s.get("id")]
        title, rounds, provider = await self.game_service.generate_daily_rounds(stories)

        if rounds:
            await self.storage.save_daily_game(
                edition_date=edition_date,
                title=title,
                drop_ids=drop_ids,
                rounds=[r.model_dump() for r in rounds],
                provider_used=provider,
            )

        logger.info(
            "Daily game ready: edition=%s rounds=%s provider=%s",
            edition_date,
            len(rounds),
            provider,
        )
        return DailyGameResponse(
            edition_date=edition_date,
            title=title,
            drop_ids=drop_ids,
            rounds=rounds,
            provider_used=provider,
            cached=False,
        )
