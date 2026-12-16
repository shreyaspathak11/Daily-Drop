import logging
import time

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware

from app.config.logging_config import configure_logging
from app.config.settings import get_settings
from app.routes.audio_routes import router as audio_router
from app.routes.crawler_routes import router as crawler_router
from app.routes.curation_routes import router as curation_router
from app.routes.editorial_routes import router as editorial_router
from app.routes.game_routes import router as game_router
from app.routes.health_routes import router as health_router
from app.routes.publish_routes import router as publish_router
from app.routes.schedule_routes import router as schedule_router

configure_logging()
http_logger = logging.getLogger("daily_drop.http")

OPENAPI_TAGS = [
    {"name": "Health & Status", "description": "Service readiness and configuration checks."},
    {
        "name": "News Crawler",
        "description": "Live multi-channel AI, paper, and Indian tech news crawling.",
    },
    {
        "name": "Editorial Filter",
        "description": "AI gatekeeper that removes repetitive, unnecessary, and mixed-info news.",
    },
    {
        "name": "AI Curation & Rewrite",
        "description": "On-demand URL summarization and admin AI rewrites.",
    },
    {
        "name": "Publishing",
        "description": "Scheduled publishing, auto-pilot promotion, and push webhooks.",
    },
    {
        "name": "Schedule",
        "description": "Dynamic admin-configured fetch and publish schedule evaluation.",
    },
    {
        "name": "Audio Briefings & Neural TTS",
        "description": "Pre-rendered Top 5 briefings and neural MP3 synthesis.",
    },
    {
        "name": "Daily Drop Game",
        "description": "Once-per-day gamified Catch the Drop Fact-vs-Myth news challenge.",
    },
]

app = FastAPI(
    title="Daily Drop AI Agent Service",
    version="2.0.0",
    description="Modular OOP news crawling, Groq curation, publishing, and Neural TTS service for Daily Drop.",
    openapi_tags=OPENAPI_TAGS,
)

settings = get_settings()
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origin_list,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.middleware("http")
async def log_requests(request: Request, call_next):
    started = time.perf_counter()
    try:
        response = await call_next(request)
        elapsed_ms = int((time.perf_counter() - started) * 1000)
        http_logger.info(
            "%s %s -> %s (%dms)",
            request.method,
            request.url.path,
            response.status_code,
            elapsed_ms,
        )
        return response
    except Exception:
        elapsed_ms = int((time.perf_counter() - started) * 1000)
        http_logger.exception(
            "%s %s -> 500 unhandled exception (%dms)",
            request.method,
            request.url.path,
            elapsed_ms,
        )
        raise


app.include_router(health_router)
app.include_router(crawler_router)
app.include_router(editorial_router)
app.include_router(curation_router)
app.include_router(publish_router)
app.include_router(schedule_router)
app.include_router(audio_router)
app.include_router(game_router)
