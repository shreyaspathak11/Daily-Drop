from fastapi import APIRouter, Depends

from app.config.auth import verify_admin_api_key
from app.config.settings import Settings, get_settings
from app.controllers.editorial_controller import EditorialController
from app.models.editorial import FilterDraftsRequest, FilterDraftsResponse

router = APIRouter(prefix="/agents", tags=["Editorial Filter"])


@router.post(
    "/filter-drafts",
    response_model=FilterDraftsResponse,
    dependencies=[Depends(verify_admin_api_key)],
    summary="Filter pending drafts for duplicates, noise, and mixed-info stories",
    description=(
        "Runs the two-stage AI Editorial Filter Agent over pending draft drops in Supabase, "
        "comparing them against each other and recently published drops (last 72h). Automatically "
        "marks repetitive, unnecessary, or mixed-info drafts as rejected unless dry_run=true."
    ),
    responses={
        401: {"description": "Missing or invalid X-ADMIN-API-KEY header."},
    },
)
async def filter_pending_drafts(
    payload: FilterDraftsRequest | None = None,
    current_settings: Settings = Depends(get_settings),
) -> FilterDraftsResponse:
    return await EditorialController(current_settings).filter_pending_drafts(
        payload or FilterDraftsRequest()
    )
