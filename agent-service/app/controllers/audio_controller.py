import base64
from datetime import datetime, timedelta, timezone
import logging

from fastapi import HTTPException, status

from app.config.constants import DAILY_BRIEFING_UTC_OFFSET_HOURS, DEFAULT_ANCHOR_VOICE
from app.config.settings import Settings
from app.models.audio import (
    SynthesizeAudioRequest,
    SynthesizeAudioResponse,
    TopBriefingResponse,
    WordTimingItem,
)
from app.services.briefing_script_service import BriefingScriptService
from app.services.neural_tts_service import NeuralTTSService
from app.services.supabase_storage_service import SupabaseStorageService

logger = logging.getLogger("daily_drop.controller.audio")


class AudioController:
    """Coordinates Top 5 briefing caching, Groq script merging, neural TTS synthesis, and Storage uploads."""

    def __init__(
        self,
        settings: Settings,
        storage: SupabaseStorageService | None = None,
        script_service: BriefingScriptService | None = None,
        tts_service: NeuralTTSService | None = None,
    ) -> None:
        self.storage = storage or SupabaseStorageService(settings)
        self.script_service = script_service or BriefingScriptService(settings)
        self.tts_service = tts_service or NeuralTTSService()

    def _today_edition_key(self) -> str:
        ist_tz = timezone(timedelta(hours=DAILY_BRIEFING_UTC_OFFSET_HOURS))
        return f"daily-{datetime.now(ist_tz).strftime('%Y-%m-%d')}"

    def _response_from_row(
        self,
        row: dict,
        fallback_drop_ids: list[str] | None = None,
    ) -> TopBriefingResponse:
        return TopBriefingResponse(
            id=str(row["id"]) if row.get("id") else None,
            script_text=str(row.get("script_text", "")).strip(),
            drop_ids=[str(i) for i in (row.get("drop_ids") or fallback_drop_ids or [])],
            source_hash=str(row.get("source_hash", "")),
            provider_used=str(row.get("provider_used", "cached")),
            audio_url=row.get("audio_url"),
            voice_name=str(row.get("voice_name") or DEFAULT_ANCHOR_VOICE),
            word_timings=[
                WordTimingItem.model_validate(item) for item in (row.get("word_timings") or [])
            ],
            created_at=row.get("created_at"),
        )

    async def get_or_generate_top_briefing(self, *, force: bool = False) -> TopBriefingResponse:
        top_drops = await self.storage.get_latest_published_drops(limit=5)
        drop_ids = [str(row["id"]) for row in top_drops if row.get("id")]

        if not top_drops:
            existing = await self.storage.get_latest_audio_briefing()
            if existing:
                return self._response_from_row(existing)
            return TopBriefingResponse(script_text="", provider_used="empty")

        edition_key = self._today_edition_key()

        if not force:
            existing = await self.storage.get_latest_audio_briefing()
            if (
                existing
                and existing.get("source_hash") == edition_key
                and str(existing.get("script_text", "")).strip()
                and existing.get("audio_url")
            ):
                logger.info("Serving cached daily audio briefing (edition=%s)", edition_key)
                return self._response_from_row(existing, fallback_drop_ids=drop_ids)

        logger.info(
            "Generating daily audio briefing (edition=%s drops=%s force=%s)",
            edition_key,
            len(drop_ids),
            force,
        )
        script_text, provider_used = await self.script_service.generate_merged_script(top_drops)

        audio_url: str | None = None
        voice_name = DEFAULT_ANCHOR_VOICE
        word_timings: list[dict] = []

        synthesized = await self.tts_service.synthesize(script_text, voice_name=voice_name)
        if synthesized:
            voice_name = synthesized.voice_name
            word_timings = synthesized.word_timings
            try:
                audio_url = await self.storage.upload_audio_mp3(
                    f"top-news/{edition_key}.mp3",
                    synthesized.mp3_bytes,
                )
            except Exception as exc:
                logger.warning("Failed uploading Top News MP3 to Supabase Storage: %s", exc)

        saved = await self.storage.save_audio_briefing(
            script_text=script_text,
            drop_ids=drop_ids,
            source_hash=edition_key,
            provider_used=provider_used,
            audio_url=audio_url,
            voice_name=voice_name,
            word_timings=word_timings,
        )

        return TopBriefingResponse(
            id=str(saved["id"]) if saved and saved.get("id") else None,
            script_text=script_text,
            drop_ids=drop_ids,
            source_hash=edition_key,
            provider_used=provider_used,
            audio_url=audio_url,
            voice_name=voice_name,
            word_timings=[WordTimingItem.model_validate(item) for item in word_timings],
            created_at=saved.get("created_at") if saved else None,
        )

    async def synthesize_audio(self, payload: SynthesizeAudioRequest) -> SynthesizeAudioResponse:
        result = await self.tts_service.synthesize(payload.text, voice_name=payload.voice_name)
        if not result:
            logger.error("Neural audio synthesis failed (chars=%s)", len(payload.text))
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Neural audio synthesis is temporarily unavailable.",
            )

        return SynthesizeAudioResponse(
            audio_base64=base64.b64encode(result.mp3_bytes).decode("ascii"),
            voice_name=result.voice_name,
            word_timings=[WordTimingItem.model_validate(item) for item in result.word_timings],
            duration_ms=result.duration_ms,
        )
