from dataclasses import dataclass

from pydantic import BaseModel, Field

from app.config.constants import DEFAULT_ANCHOR_VOICE


@dataclass
class SynthesizedAudio:
    mp3_bytes: bytes
    voice_name: str
    word_timings: list[dict]
    duration_ms: int


class WordTimingItem(BaseModel):
    text: str
    offsetMs: int
    durationMs: int
    charStart: int
    charEnd: int


class TopBriefingResponse(BaseModel):
    id: str | None = None
    script_text: str
    drop_ids: list[str] = Field(default_factory=list)
    source_hash: str = ""
    provider_used: str = "groq"
    audio_url: str | None = None
    voice_name: str = DEFAULT_ANCHOR_VOICE
    word_timings: list[WordTimingItem] = Field(default_factory=list)
    created_at: str | None = None


class SynthesizeAudioRequest(BaseModel):
    text: str = Field(min_length=2, max_length=4000)
    voice_name: str = DEFAULT_ANCHOR_VOICE


class SynthesizeAudioResponse(BaseModel):
    audio_base64: str
    voice_name: str
    word_timings: list[WordTimingItem] = Field(default_factory=list)
    duration_ms: int = 0
