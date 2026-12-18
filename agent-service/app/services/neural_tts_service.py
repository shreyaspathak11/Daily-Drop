import asyncio
from collections.abc import AsyncIterator
import logging
import re

import edge_tts

from app.config.constants import DEFAULT_ANCHOR_VOICE
from app.models.audio import SynthesizedAudio
from app.utils.word_timing_utils import align_word_timings

logger = logging.getLogger("daily_drop.tts")

_TTS_STREAM_TIMEOUT_SECONDS = 18.0


class NeuralTTSService:
    """Synthesizes studio neural MP3 audio and exact millisecond word timings via edge-tts."""

    async def _collect_stream(
        self,
        cleaned: str,
        voice_name: str,
    ) -> tuple[bytes, list[tuple[str, int, int]]]:
        communicate = edge_tts.Communicate(
            cleaned,
            voice_name,
            boundary="WordBoundary",
        )
        audio_chunks: list[bytes] = []
        raw_boundaries: list[tuple[str, int, int]] = []

        async for chunk in communicate.stream():
            chunk_type = chunk.get("type")
            if chunk_type == "audio" and chunk.get("data"):
                audio_chunks.append(chunk["data"])
            elif chunk_type == "WordBoundary":
                text = str(chunk.get("text") or "")
                offset_ms = int(chunk.get("offset", 0)) // 10_000
                duration_ms = int(chunk.get("duration", 0)) // 10_000
                raw_boundaries.append((text, offset_ms, duration_ms))

        return b"".join(audio_chunks), raw_boundaries

    async def synthesize(
        self,
        script_text: str,
        voice_name: str = DEFAULT_ANCHOR_VOICE,
    ) -> SynthesizedAudio | None:
        cleaned = re.sub(r"\s+", " ", (script_text or "")).strip()
        if not cleaned:
            return None

        try:
            mp3_bytes, raw_boundaries = await asyncio.wait_for(
                self._collect_stream(cleaned, voice_name),
                timeout=_TTS_STREAM_TIMEOUT_SECONDS,
            )
            if not mp3_bytes:
                return None

            aligned = align_word_timings(cleaned, raw_boundaries)
            duration_ms = aligned[-1]["offsetMs"] + aligned[-1]["durationMs"] if aligned else 0
            logger.info(
                "Synthesized neural MP3: voice=%s bytes=%s words=%s duration_ms=%s",
                voice_name,
                len(mp3_bytes),
                len(aligned),
                duration_ms,
            )
            return SynthesizedAudio(
                mp3_bytes=mp3_bytes,
                voice_name=voice_name,
                word_timings=aligned,
                duration_ms=duration_ms,
            )
        except TimeoutError:
            logger.warning(
                "Neural TTS synthesis timed out after %ss (chars=%s)",
                _TTS_STREAM_TIMEOUT_SECONDS,
                len(cleaned),
            )
            return None
        except Exception as exc:
            logger.warning("Neural TTS synthesis failed: %s", exc)
            return None

    async def stream_mp3_chunks(
        self,
        script_text: str,
        voice_name: str = DEFAULT_ANCHOR_VOICE,
    ) -> AsyncIterator[bytes]:
        """Yields raw MP3 chunks progressively as Edge TTS generates them (low TTFB)."""
        cleaned = re.sub(r"\s+", " ", (script_text or "")).strip()
        if not cleaned:
            return
        communicate = edge_tts.Communicate(cleaned, voice_name)
        async for chunk in communicate.stream():
            if chunk.get("type") == "audio" and chunk.get("data"):
                yield bytes(chunk["data"])
