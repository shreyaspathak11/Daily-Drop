from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.responses import StreamingResponse

from app.config.auth import verify_admin_api_key
from app.config.constants import DEFAULT_ANCHOR_VOICE
from app.config.settings import Settings, get_settings
from app.controllers.audio_controller import AudioController
from app.models.audio import (
    SynthesizeAudioRequest,
    SynthesizeAudioResponse,
    TopBriefingResponse,
)
from app.services.neural_tts_service import NeuralTTSService

router = APIRouter(prefix="/audio", tags=["Audio Briefings & Neural TTS"])


@router.get(
    "/top-briefing",
    response_model=TopBriefingResponse,
    summary="Get unified Top 5 AI audio briefing",
    description=(
        "Returns the cached unified Top 5 spoken broadcast script, Supabase Storage MP3 URL, "
        "and exact millisecond word timestamps. Automatically regenerates when the latest 5 published "
        "drops change."
    ),
)
async def get_top_briefing(
    current_settings: Settings = Depends(get_settings),
) -> TopBriefingResponse:
    return await AudioController(current_settings).get_or_generate_top_briefing(force=False)


@router.post(
    "/top-briefing/refresh",
    response_model=TopBriefingResponse,
    dependencies=[Depends(verify_admin_api_key)],
    summary="Force-regenerate Top 5 AI audio briefing",
    description=(
        "Forces Groq script regeneration and fresh Edge Neural MP3 + word-timing synthesis "
        "for the latest 5 published drops, updating Supabase Storage and public.audio_briefings."
    ),
    responses={
        401: {"description": "Missing or invalid X-ADMIN-API-KEY header."},
    },
)
async def refresh_top_briefing(
    current_settings: Settings = Depends(get_settings),
) -> TopBriefingResponse:
    return await AudioController(current_settings).get_or_generate_top_briefing(force=True)


@router.post(
    "/synthesize",
    response_model=SynthesizeAudioResponse,
    summary="Synthesize neural MP3 for custom text",
    description=(
        "Generates base64-encoded studio neural MP3 audio and exact millisecond word timings "
        "for single-story audio playback."
    ),
    responses={
        503: {"description": "Neural audio synthesis is temporarily unavailable."},
    },
)
async def synthesize_audio(
    payload: SynthesizeAudioRequest,
    current_settings: Settings = Depends(get_settings),
) -> SynthesizeAudioResponse:
    return await AudioController(current_settings).synthesize_audio(payload)


@router.post(
    "/stream",
    summary="Stream neural MP3 audio progressively",
    description=(
        "Streams raw audio/mpeg bytes directly as Edge Neural TTS generates them so clients "
        "begin playback immediately instead of waiting for full-file Base64 buffering."
    ),
)
async def stream_audio(
    payload: SynthesizeAudioRequest,
) -> StreamingResponse:
    text = (payload.text or "").strip()
    if not text:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Text is required for audio streaming.",
        )
    voice = payload.voice_name or DEFAULT_ANCHOR_VOICE
    tts = NeuralTTSService()
    return StreamingResponse(
        tts.stream_mp3_chunks(text, voice_name=voice),
        media_type="audio/mpeg",
        headers={
            "Cache-Control": "public, max-age=86400",
            "X-Audio-Mode": "progressive-stream",
        },
    )
