from fastapi import APIRouter, Body, Depends

from app.config.auth import verify_admin_api_key
from app.config.settings import Settings, get_settings
from app.controllers.publish_controller import PublishController
from app.models.publish import PublishScheduledRequest, PublishScheduledResponse

router = APIRouter(prefix="/drops", tags=["Publishing"])


@router.post(
    "/publish-scheduled",
    response_model=PublishScheduledResponse,
    dependencies=[Depends(verify_admin_api_key)],
    summary="Publish scheduled drops using admin-configured auto-post settings",
    description=(
        "Publishes queued scheduled drops in Supabase. When respect_schedule=true (automated cron), "
        "skips publishing if admin has paused auto-posting. Otherwise promotes queued drops or a "
        "top curated batch, refreshes the Top 5 neural audio briefing and Catch the Drop game, and "
        "triggers Web PWA push notifications."
    ),
    responses={
        401: {"description": "Missing or invalid X-ADMIN-API-KEY header."},
    },
)
async def publish_scheduled(
    payload: PublishScheduledRequest | None = Body(default=None),
    current_settings: Settings = Depends(get_settings),
) -> PublishScheduledResponse:
    respect_schedule = bool(payload.respect_schedule) if payload else False
    return await PublishController(current_settings).publish_scheduled(
        respect_schedule=respect_schedule
    )
