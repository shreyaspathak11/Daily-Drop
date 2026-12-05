import hashlib
import json
import logging
import re

import httpx

from app.config import Settings
from app.models.schemas import TopBriefingResponse, WordTimingItem
from app.providers.llm_provider import GROQ_CHAT_URL
from app.services.neural_tts import DEFAULT_ANCHOR_VOICE, synthesize_neural_speech
from app.services.supabase_client import SupabaseStore

logger = logging.getLogger("daily_drop.anchor")

MERGED_BRIEFING_SYSTEM_PROMPT = """You are a sharp, warm prime-time TV tech news anchor hosting "Daily Drop" (like Bloomberg Tech or BBC Click).

Your job is to merge today's top tech news stories into ONE single, cohesive, continuous spoken broadcast script — written as one unified monologue that sounds completely natural when read aloud by text-to-speech AND clean when shown line-by-line as live captions.

Strict rules:
- Output ONE continuous broadcast script combining all provided stories seamlessly (roughly 170 to 240 words total).
- Open with a crisp, natural anchor greeting (e.g. "Welcome to Daily Drop. Leading today's tech briefing...").
- Connect every story smoothly with natural anchor transitions ("Next up...", "Meanwhile...", "Shifting over to...", "And wrapping up today's briefing...").
- End with one short, warm sign-off ("That's your Daily Drop — stay sharp, and we'll see you next time.").
- NEVER mention numbers like "top 5", "story 1", "bullet 1", "point 2", "What happened:", raw URLs, markdown symbols, asterisks, or emojis.
- Write clean, well-punctuated sentences so each sentence reads crisply both aloud and as a synced caption line.

Return ONLY valid JSON:
{
  "script_text": "<the complete unified spoken broadcast script>"
}"""


def _clean_spoken_text(text: str) -> str:
    cleaned = re.sub(r"[*_`#]+", "", str(text or "")).strip()
    return re.sub(r"\s+", " ", cleaned)


def _extract_json_object(raw_text: str) -> dict:
    cleaned = raw_text.strip()
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*|\s*```$", "", cleaned, flags=re.DOTALL)
    start, end = cleaned.find("{"), cleaned.rfind("}")
    if start != -1 and end > start:
        cleaned = cleaned[start : end + 1]
    return json.loads(cleaned)


def _hash_drop_ids(drop_ids: list[str]) -> str:
    return hashlib.sha256(",".join(drop_ids).encode("utf-8")).hexdigest()


def _response_from_row(row: dict, fallback_drop_ids: list[str] | None = None) -> TopBriefingResponse:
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


async def generate_merged_briefing_text(
    drops: list[dict],
    settings: Settings,
) -> tuple[str, str]:
    """Merges the top published drops into one unified broadcast script via Groq."""
    if not drops:
        return ("", "empty")
    if not settings.groq_api_key or "your-groq" in settings.groq_api_key:
        raise RuntimeError("GROQ_API_KEY is not configured for audio briefing generation.")

    stories_payload = [
        {
            "source": str(d.get("source", "tech")).upper(),
            "headline": _clean_spoken_text(d.get("title", "")),
            "facts": [
                _clean_spoken_text(b)
                for b in (d.get("summary_bullets") or [])[:3]
                if str(b).strip()
            ],
        }
        for d in drops[:5]
    ]
    user_prompt = (
        f"Merge these {len(stories_payload)} top tech stories into ONE cohesive Daily Drop broadcast script:\n"
        f"{json.dumps(stories_payload, ensure_ascii=False)}"
    )
    headers = {
        "Authorization": f"Bearer {settings.groq_api_key}",
        "Content-Type": "application/json",
    }
    models = list(dict.fromkeys([settings.groq_model, "openai/gpt-oss-120b"]))

    async with httpx.AsyncClient(timeout=22.0) as client:
        for model_name in models:
            payload: dict = {
                "model": model_name,
                "temperature": 0.45,
                "response_format": {"type": "json_object"},
                "messages": [
                    {"role": "system", "content": MERGED_BRIEFING_SYSTEM_PROMPT},
                    {"role": "user", "content": user_prompt},
                ],
            }
            if model_name.startswith("openai/gpt-oss"):
                payload["reasoning_effort"] = "low"

            try:
                res = await client.post(GROQ_CHAT_URL, headers=headers, json=payload)
                if res.status_code != 200:
                    logger.warning("Merged briefing model %s returned %s", model_name, res.status_code)
                    continue
                data = res.json()
                parsed = _extract_json_object(data["choices"][0]["message"]["content"])
                script_text = _clean_spoken_text(parsed.get("script_text", ""))
                if len(script_text) >= 60:
                    return (script_text, f"groq:{model_name}")
            except Exception as exc:
                logger.warning("Merged briefing failed on %s: %s", model_name, exc)

    raise RuntimeError("Groq failed to generate merged audio briefing script.")


async def generate_and_store_top_briefing(
    settings: Settings,
    *,
    force: bool = False,
) -> TopBriefingResponse:
    """Returns the pre-generated unified Top 5 AI briefing from Supabase, regenerating when drops change."""
    store = SupabaseStore(settings)
    top_drops = await store.get_latest_published_drops(limit=5)
    drop_ids = [str(row["id"]) for row in top_drops if row.get("id")]

    if not top_drops:
        existing = await store.get_latest_audio_briefing()
        return _response_from_row(existing) if existing else TopBriefingResponse(script_text="", provider_used="empty")

    source_hash = _hash_drop_ids(drop_ids)

    if not force:
        existing = await store.get_latest_audio_briefing()
        if (
            existing
            and existing.get("source_hash") == source_hash
            and str(existing.get("script_text", "")).strip()
            and existing.get("audio_url")
        ):
            return _response_from_row(existing, fallback_drop_ids=drop_ids)

    script_text, provider_used = await generate_merged_briefing_text(top_drops, settings)

    audio_url: str | None = None
    voice_name = DEFAULT_ANCHOR_VOICE
    word_timings: list[dict] = []

    synthesized = await synthesize_neural_speech(script_text, voice_name=voice_name)
    if synthesized:
        voice_name = synthesized.voice_name
        word_timings = synthesized.word_timings
        try:
            audio_url = await store.upload_audio_mp3(
                f"top-news/{source_hash[:16]}.mp3",
                synthesized.mp3_bytes,
            )
        except Exception as exc:
            logger.warning("Failed uploading Top News MP3 to Supabase Storage: %s", exc)

    saved = await store.save_audio_briefing(
        script_text=script_text,
        drop_ids=drop_ids,
        source_hash=source_hash,
        provider_used=provider_used,
        audio_url=audio_url,
        voice_name=voice_name,
        word_timings=word_timings,
    )

    return TopBriefingResponse(
        id=str(saved["id"]) if saved and saved.get("id") else None,
        script_text=script_text,
        drop_ids=drop_ids,
        source_hash=source_hash,
        provider_used=provider_used,
        audio_url=audio_url,
        voice_name=voice_name,
        word_timings=[WordTimingItem.model_validate(item) for item in word_timings],
        created_at=saved.get("created_at") if saved else None,
    )
