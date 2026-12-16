from fastapi import APIRouter, Depends

from app.config.auth import verify_admin_api_key
from app.config.settings import Settings, get_settings
from app.controllers.game_controller import GameController
from app.models.game import DailyGameResponse

router = APIRouter(prefix="/game", tags=["Daily Drop Game"])


@router.get(
    "/today",
    response_model=DailyGameResponse,
    summary="Fetch today's cached Catch the Drop daily game",
    description=(
        "Returns today's IST Catch the Drop Fact-vs-Myth game (cached once per day in Supabase). "
        "Generates via Groq once on the first request of the day."
    ),
)
async def get_today_game(
    current_settings: Settings = Depends(get_settings),
) -> DailyGameResponse:
    return await GameController(current_settings).get_or_generate_today(force=False)


@router.post(
    "/today/refresh",
    response_model=DailyGameResponse,
    dependencies=[Depends(verify_admin_api_key)],
    summary="Force regenerate today's Catch the Drop game",
    responses={401: {"description": "Missing or invalid X-ADMIN-API-KEY header."}},
)
async def refresh_today_game(
    current_settings: Settings = Depends(get_settings),
) -> DailyGameResponse:
    return await GameController(current_settings).get_or_generate_today(force=True)
