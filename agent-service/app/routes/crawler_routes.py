from fastapi import APIRouter, Depends

from app.config.auth import verify_admin_api_key
from app.config.settings import Settings, get_settings
from app.controllers.crawler_controller import CrawlerController
from app.models.crawler import LiveFetchResponse, RunAgentRequest

router = APIRouter(prefix="/agents", tags=["News Crawler"])


@router.post(
    "/fetch-live",
    response_model=LiveFetchResponse,
    dependencies=[Depends(verify_admin_api_key)],
    summary="Crawl live AI & tech news channels",
    description=(
        "Synchronously crawls one or all 7 channels (Anthropic, Reddit, Global & Indian AI RSS feeds, "
        "Web News search, Hacker News, GitRadar, and arXiv + HF Daily Papers), deduplicates against "
        "Supabase, rewrites stories into 60-second shorts via Groq, and saves drafts."
    ),
    responses={
        401: {"description": "Missing or invalid X-ADMIN-API-KEY header."},
    },
)
async def fetch_live_news(
    payload: RunAgentRequest,
    current_settings: Settings = Depends(get_settings),
) -> LiveFetchResponse:
    return await CrawlerController(current_settings).fetch_live(payload)
