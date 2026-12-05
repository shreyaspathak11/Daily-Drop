from fastapi import APIRouter, Depends

from app.config.settings import Settings, get_settings

router = APIRouter(tags=["Health & Status"])


@router.get(
    "/",
    summary="Service banner",
    description="Returns basic service metadata and a pointer to the /health endpoint.",
)
async def root_status() -> dict:
    return {
        "service": "Daily Drop AI Agent Service",
        "status": "ok",
        "health": "/health",
    }


@router.get(
    "/health",
    summary="Health check",
    description="Reports live service readiness, active Groq model, and Supabase configuration state.",
)
async def health_check(current_settings: Settings = Depends(get_settings)) -> dict:
    return {
        "status": "ok",
        "llm_provider": "groq",
        "groq_model": current_settings.groq_model,
        "supabase_configured": current_settings.is_supabase_configured,
    }
