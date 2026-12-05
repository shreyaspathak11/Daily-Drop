from fastapi import APIRouter, Depends

from app.config.auth import verify_admin_api_key
from app.config.settings import Settings, get_settings
from app.controllers.publish_controller import PublishController
from app.models.publish import PublishScheduledResponse

router = APIRouter(prefix="/drops", tags=["Publishing"])


@router.post(
    "/publish-scheduled",
    response_model=PublishScheduledResponse,
    dependencies=[Depends(verify_admin_api_key)],
    summary="Publish scheduled drops or run 3h auto-pilot",
    description=(
        "Publishes all scheduled drops in Supabase. If none are scheduled and no drop was published "
        "in the last 3 hours, promotes a balanced batch of 5 top drafts (guaranteeing 1 fresh research "
        "paper and 1 Indian AI story when available), refreshes the Top 5 neural audio briefing, and "
        "triggers Web PWA push notifications."
    ),
    responses={
        401: {"description": "Missing or invalid X-ADMIN-API-KEY header."},
    },
)
async def publish_scheduled(
    current_settings: Settings = Depends(get_settings),
) -> PublishScheduledResponse:
    return await PublishController(current_settings).publish_scheduled()
