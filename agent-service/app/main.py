import base64

from fastapi import BackgroundTasks, Depends, FastAPI, Header, HTTPException, status
from fastapi.middleware.cors import CORSMiddleware

from app.config import Settings, get_settings
from app.models.schemas import (
    AnchorScriptRequest,
    AnchorScriptResponse,
    LiveFetchResponse,
    PublishScheduledResponse,
    RewriteDropRequest,
    RewriteDropResponse,
    RunAgentRequest,
    RunAgentResponse,
    SummarizeUrlRequest,
    SummarizeUrlResponse,
    SynthesizeAudioRequest,
    SynthesizeAudioResponse,
    TopBriefingResponse,
    WordTimingItem,
)
from app.pipeline.curator import (
    curate_agent_run,
    fetch_and_curate_live,
    publish_and_notify,
    rewrite_existing_drop,
    summarize_friend_url,
)
from app.services.anchor_narrator import (
    generate_anchor_script,
    generate_and_store_top_briefing,
)
from app.services.neural_tts import synthesize_neural_speech
from app.services.supabase_client import SupabaseStore

app = FastAPI(
    title="Daily Drop AI Agent Service",
    version="1.0.0",
    description="Autonomous fetcher and LLM curation service for Daily Drop.",
)

settings = get_settings()
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origin_list,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


def verify_admin_api_key(
    x_admin_api_key: str | None = Header(default=None, alias="X-ADMIN-API-KEY"),
    current_settings: Settings = Depends(get_settings),
) -> None:
    if not x_admin_api_key or x_admin_api_key != current_settings.admin_api_key:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or missing X-ADMIN-API-KEY header.",
        )


@app.get("/")
async def root_status() -> dict:
    return {
        "service": "Daily Drop AI Agent Service",
        "status": "ok",
        "health": "/health",
    }


@app.get("/health")
async def health_check(current_settings: Settings = Depends(get_settings)) -> dict:
    return {
        "status": "ok",
        "llm_provider": current_settings.llm_provider,
        "supabase_configured": current_settings.is_supabase_configured,
    }


@app.post(
    "/agents/run",
    response_model=RunAgentResponse,
    dependencies=[Depends(verify_admin_api_key)],
)
async def trigger_agent_run(
    payload: RunAgentRequest,
    background_tasks: BackgroundTasks,
    current_settings: Settings = Depends(get_settings),
) -> RunAgentResponse:
    store = SupabaseStore(current_settings)
    run_id = await store.create_agent_run(payload.agent)
    background_tasks.add_task(curate_agent_run, payload.agent, current_settings, run_id)
    return RunAgentResponse(
        run_id=run_id,
        agent=payload.agent,
        status="running",
        message=f"Queued background run for '{payload.agent}'.",
    )


@app.post(
    "/agents/fetch-live",
    response_model=LiveFetchResponse,
    dependencies=[Depends(verify_admin_api_key)],
)
async def fetch_live_news(
    payload: RunAgentRequest,
    current_settings: Settings = Depends(get_settings),
) -> LiveFetchResponse:
    """Runs live HN, arXiv, and GitHub crawlers synchronously and returns freshly curated drops + logs."""
    store = SupabaseStore(current_settings)
    run_id = await store.create_agent_run(payload.agent)
    return await fetch_and_curate_live(
        agent_name=payload.agent,
        settings=current_settings,
        existing_urls=payload.existing_urls,
        limit_per_source=payload.limit_per_source,
        run_id=run_id,
    )


@app.post(
    "/agents/summarize-url",
    response_model=SummarizeUrlResponse,
    dependencies=[Depends(verify_admin_api_key)],
)
async def summarize_url(
    payload: SummarizeUrlRequest,
    current_settings: Settings = Depends(get_settings),
) -> SummarizeUrlResponse:
    return await summarize_friend_url(payload, current_settings)


@app.post(
    "/agents/rewrite-drop",
    response_model=RewriteDropResponse,
    dependencies=[Depends(verify_admin_api_key)],
)
async def rewrite_drop(
    payload: RewriteDropRequest,
    current_settings: Settings = Depends(get_settings),
) -> RewriteDropResponse:
    """Scrape fresh source context and rewrite headline + 3-bullet summary with AI."""
    return await rewrite_existing_drop(payload, current_settings)


@app.post(
    "/drops/publish-scheduled",
    response_model=PublishScheduledResponse,
    dependencies=[Depends(verify_admin_api_key)],
)
async def publish_scheduled(
    current_settings: Settings = Depends(get_settings),
) -> PublishScheduledResponse:
    return await publish_and_notify(current_settings)


@app.post(
    "/audio/anchor-script",
    response_model=AnchorScriptResponse,
)
async def create_anchor_script(
    payload: AnchorScriptRequest,
    current_settings: Settings = Depends(get_settings),
) -> AnchorScriptResponse:
    """Rewrite news shorts into a natural TV news anchor spoken broadcast script."""
    return await generate_anchor_script(payload, current_settings)


@app.get(
    "/audio/top-briefing",
    response_model=TopBriefingResponse,
)
async def get_top_briefing(
    current_settings: Settings = Depends(get_settings),
) -> TopBriefingResponse:
    """Return the pre-generated merged Top 5 AI broadcast script stored in Supabase."""
    return await generate_and_store_top_briefing(current_settings, force=False)


@app.post(
    "/audio/top-briefing/refresh",
    response_model=TopBriefingResponse,
    dependencies=[Depends(verify_admin_api_key)],
)
async def refresh_top_briefing(
    current_settings: Settings = Depends(get_settings),
) -> TopBriefingResponse:
    """Force-regenerate and store a fresh merged Top 5 AI broadcast script."""
    return await generate_and_store_top_briefing(current_settings, force=True)


@app.post(
    "/audio/synthesize",
    response_model=SynthesizeAudioResponse,
)
async def synthesize_audio(
    payload: SynthesizeAudioRequest,
) -> SynthesizeAudioResponse:
    """Synthesize neural studio MP3 + exact word timestamps for single-story playback."""
    result = await synthesize_neural_speech(
        payload.text,
        voice_name=payload.voice_name,
    )
    if not result:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Neural audio synthesis is temporarily unavailable.",
        )
    return SynthesizeAudioResponse(
        audio_base64=base64.b64encode(result.mp3_bytes).decode("ascii"),
        voice_name=result.voice_name,
        word_timings=[
            WordTimingItem.model_validate(item) for item in result.word_timings
        ],
        duration_ms=result.duration_ms,
    )
