from fastapi import APIRouter, Depends

from app.config.auth import verify_admin_api_key
from app.config.settings import Settings, get_settings
from app.controllers.schedule_controller import ScheduleController
from app.models.schedule import (
    MarkScheduleRanRequest,
    MarkScheduleRanResponse,
    ScheduleDueResponse,
)

router = APIRouter(prefix="/schedule", tags=["Schedule"])


@router.get(
    "/due",
    response_model=ScheduleDueResponse,
    dependencies=[Depends(verify_admin_api_key)],
    summary="Check whether fetch or publish jobs are currently due",
    description=(
        "Reads live admin-configured automation_settings from Supabase and reports whether "
        "scheduled news crawling or auto-publishing should run right now."
    ),
    responses={401: {"description": "Missing or invalid X-ADMIN-API-KEY header."}},
)
async def check_schedule_due(
    current_settings: Settings = Depends(get_settings),
) -> ScheduleDueResponse:
    return await ScheduleController(current_settings).check_due()


@router.post(
    "/mark-ran",
    response_model=MarkScheduleRanResponse,
    dependencies=[Depends(verify_admin_api_key)],
    summary="Record completion timestamp for a scheduled job",
    description="Updates last_fetch_at or last_publish_at in automation_settings.",
    responses={401: {"description": "Missing or invalid X-ADMIN-API-KEY header."}},
)
async def mark_schedule_ran(
    payload: MarkScheduleRanRequest,
    current_settings: Settings = Depends(get_settings),
) -> MarkScheduleRanResponse:
    return await ScheduleController(current_settings).mark_ran(payload.job)
