from fastapi import APIRouter, Depends

from app.config.auth import verify_admin_api_key
from app.config.settings import Settings, get_settings
from app.controllers.curation_controller import CurationController
from app.models.curation import (
    RewriteDropRequest,
    RewriteDropResponse,
    SummarizeUrlRequest,
    SummarizeUrlResponse,
)

router = APIRouter(prefix="/agents", tags=["AI Curation & Rewrite"])


@router.post(
    "/summarize-url",
    response_model=SummarizeUrlResponse,
    dependencies=[Depends(verify_admin_api_key)],
    summary="Summarize a community-submitted URL",
    description=(
        "Scrapes article body and og:image metadata from a submitted URL and generates a crisp "
        "headline, priority score, tags, and 3-sentence summary using Groq."
    ),
    responses={
        401: {"description": "Missing or invalid X-ADMIN-API-KEY header."},
    },
)
async def summarize_url(
    payload: SummarizeUrlRequest,
    current_settings: Settings = Depends(get_settings),
) -> SummarizeUrlResponse:
    return await CurationController(current_settings).summarize_url(payload)


@router.post(
    "/rewrite-drop",
    response_model=RewriteDropResponse,
    dependencies=[Depends(verify_admin_api_key)],
    summary="AI rewrite an existing drop",
    description=(
        "Re-scrapes fresh source context for an existing drop and regenerates its headline, "
        "tags, priority score, and 3-sentence plain-English summary via Groq."
    ),
    responses={
        401: {"description": "Missing or invalid X-ADMIN-API-KEY header."},
    },
)
async def rewrite_drop(
    payload: RewriteDropRequest,
    current_settings: Settings = Depends(get_settings),
) -> RewriteDropResponse:
    return await CurationController(current_settings).rewrite_drop(payload)
