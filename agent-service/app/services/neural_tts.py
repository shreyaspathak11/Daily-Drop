from dataclasses import dataclass
import logging
import re

import edge_tts

logger = logging.getLogger("daily_drop.tts")

DEFAULT_ANCHOR_VOICE = "en-US-AndrewNeural"


@dataclass
class SynthesizedAudio:
    mp3_bytes: bytes
    voice_name: str
    word_timings: list[dict]
    duration_ms: int


def _align_word_timings(
    script_text: str,
    raw_boundaries: list[tuple[str, int, int]],
) -> list[dict]:
    """Maps WordBoundary tokens onto exact character spans inside [script_text]."""
    aligned: list[dict] = []
    lower_script = script_text.lower()
    cursor = 0
    script_len = len(script_text)

    for word, offset_ms, duration_ms in raw_boundaries:
        token = word.strip()
        if not token:
            continue

        lower_token = token.lower()
        idx = lower_script.find(lower_token, cursor)
        if idx == -1:
            # Strip punctuation and retry near the current cursor
            alpha = re.sub(r"[^\w']", "", lower_token)
            if alpha:
                idx = lower_script.find(alpha, cursor)
                if idx != -1:
                    end_idx = min(script_len, idx + len(alpha))
                    cursor = end_idx
                    aligned.append(
                        {
                            "text": token,
                            "offsetMs": offset_ms,
                            "durationMs": duration_ms,
                            "charStart": idx,
                            "charEnd": end_idx,
                        }
                    )
                    continue
            # Keep timing anchored to current cursor so progress stays monotonic
            aligned.append(
                {
                    "text": token,
                    "offsetMs": offset_ms,
                    "durationMs": duration_ms,
                    "charStart": min(cursor, max(0, script_len - 1)),
                    "charEnd": min(cursor + len(token), script_len),
                }
            )
            continue

        end_idx = min(script_len, idx + len(token))
        cursor = end_idx
        aligned.append(
            {
                "text": token,
                "offsetMs": offset_ms,
                "durationMs": duration_ms,
                "charStart": idx,
                "charEnd": end_idx,
            }
        )

    return aligned


async def synthesize_neural_speech(
    script_text: str,
    voice_name: str = DEFAULT_ANCHOR_VOICE,
) -> SynthesizedAudio | None:
    """Synthesizes studio-grade neural MP3 audio + exact millisecond word timings."""
    cleaned = re.sub(r"\s+", " ", (script_text or "")).strip()
    if not cleaned:
        return None

    try:
        communicate = edge_tts.Communicate(
            cleaned,
            voice_name,
            boundary="WordBoundary",
        )
        audio_chunks: list[bytes] = []
        raw_boundaries: list[tuple[str, int, int]] = []

        async for chunk in communicate.stream():
            chunk_type = chunk.get("type")
            if chunk_type == "audio":
                data = chunk.get("data")
                if data:
                    audio_chunks.append(data)
            elif chunk_type == "WordBoundary":
                text = str(chunk.get("text") or "")
                # Edge TTS offsets/durations are in 100-nanosecond ticks (10,000 ticks = 1 ms)
                offset_ms = int(chunk.get("offset", 0)) // 10_000
                duration_ms = int(chunk.get("duration", 0)) // 10_000
                raw_boundaries.append((text, offset_ms, duration_ms))

        mp3_bytes = b"".join(audio_chunks)
        if not mp3_bytes:
            return None

        aligned = _align_word_timings(cleaned, raw_boundaries)
        duration_ms = (
            aligned[-1]["offsetMs"] + aligned[-1]["durationMs"]
            if aligned
            else 0
        )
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
    except Exception as exc:
        logger.warning("Neural TTS synthesis failed: %s", exc)
        return None
