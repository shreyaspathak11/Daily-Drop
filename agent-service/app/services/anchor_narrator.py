from collections import OrderedDict
import hashlib
import json
import logging
import re

import httpx

from app.config import Settings
from app.models.schemas import (
    AnchorScriptRequest,
    AnchorScriptResponse,
    AnchorSegmentOutput,
    TopBriefingResponse,
    WordTimingItem,
)
from app.services.neural_tts import DEFAULT_ANCHOR_VOICE, synthesize_neural_speech
from app.services.supabase_client import SupabaseStore

logger = logging.getLogger("daily_drop.anchor")

ANCHOR_SYSTEM_PROMPT = """You are a sharp, charismatic prime-time TV tech news anchor hosting "Daily Drop" (similar to Bloomberg Tech, CNBC TechCheck, or BBC Click).

Your job is to turn brief tech news items into a SMOOTH, NATURAL SPOKEN BROADCAST SCRIPT that sounds like a real human anchor speaking live on television — NEVER like bullet points or a robotic list.

Strict storytelling rules:
- Write flowing, conversational spoken English — as if you are speaking directly to a curious tech viewer on air.
- NEVER say "Point 1", "Bullet 1", "Story 1 of 5", "What happened:", "Results:", or read raw URLs/hashtags.
- Weave the headline, key facts, and why it matters seamlessly into ONE tight, engaging spoken narrative per story (35 to 60 words per story — punchy, vivid, easy to follow by ear).
- For a multi-story briefing (mode "top5" or "full"):
  - Start the VERY FIRST story with a crisp, energetic anchor opening (e.g., "Welcome to Daily Drop. Leading today's tech briefing..." or "Good to have you on Daily Drop. Our top story right now...").
  - Use smooth, natural TV anchor segues at the start of subsequent stories (e.g., "Moving over to the AI labs...", "Meanwhile, in open-source engineering...", "Next up on our radar...", "And wrapping up today's briefing...").
  - End the LAST story with a warm, snappy one-sentence sign-off (e.g., "That's your Daily Drop — stay sharp, and we'll see you on the next story.").
- For a single story (mode "single"):
  - Jump straight into an engaging broadcast take on that single story with zero filler intro.
- Avoid awkward acronyms, markdown symbols, asterisks, or emojis — write pure speakable text for text-to-speech.

Return ONLY valid JSON with this exact shape:
{
  "segments": [
    {
      "drop_id": "<exact drop_id from input>",
      "anchor_script": "<spoken TV news anchor paragraph for this story>"
    }
  ]
}"""

_SCRIPT_CACHE: OrderedDict[str, AnchorScriptResponse] = OrderedDict()
_MAX_CACHE_ENTRIES = 64


def _cache_key(request: AnchorScriptRequest) -> str:
    raw = json.dumps(
        {
            "mode": request.mode,
            "stories": [
                {
                    "id": s.drop_id,
                    "t": s.title,
                    "b": s.bullets,
                }
                for s in request.stories
            ],
        },
        sort_keys=True,
    )
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()


def _clean_spoken_text(text: str) -> str:
    cleaned = re.sub(r"[*_`#]+", "", str(text or "")).strip()
    cleaned = re.sub(r"\s+", " ", cleaned)
    return cleaned


def _extract_json_object(raw_text: str) -> dict:
    cleaned = raw_text.strip()
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*|\s*```$", "", cleaned, flags=re.DOTALL)
    start = cleaned.find("{")
    end = cleaned.rfind("}")
    if start != -1 and end != -1 and end > start:
        cleaned = cleaned[start : end + 1]
    return json.loads(cleaned)


def _fallback_narrative_segments(
    request: AnchorScriptRequest,
) -> list[AnchorSegmentOutput]:
    transitions = [
        "Welcome to Daily Drop. Leading our tech briefing right now, ",
        "Shifting gears to our next story, ",
        "Meanwhile, across the tech world, ",
        "Also catching attention today, ",
        "And rounding out our briefing, ",
    ]
    total = len(request.stories)
    segments: list[AnchorSegmentOutput] = []

    for idx, story in enumerate(request.stories):
        clean_bullets = [
            _clean_spoken_text(b).rstrip(".") for b in story.bullets if b.strip()
        ]
        headline = _clean_spoken_text(story.title).rstrip(".")

        if request.mode == "single":
            lead = f"Here's the latest on {headline}. "
        else:
            lead = transitions[min(idx, len(transitions) - 1)]
            if idx == 0:
                lead += f"{headline}. "
            else:
                lead += f"{headline}. "

        body = ". ".join(clean_bullets) + ("." if clean_bullets else "")
        outro = (
            " That wraps up your Daily Drop briefing."
            if request.mode != "single" and idx == total - 1 and total > 1
            else ""
        )
        segments.append(
            AnchorSegmentOutput(
                drop_id=story.drop_id,
                anchor_script=f"{lead}{body}{outro}".strip(),
            )
        )

    return segments


async def generate_anchor_script(
    request: AnchorScriptRequest,
    settings: Settings,
) -> AnchorScriptResponse:
    if not request.stories:
        return AnchorScriptResponse(segments=[], provider_used="empty")

    key = _cache_key(request)
    if key in _SCRIPT_CACHE:
        _SCRIPT_CACHE.move_to_end(key)
        return _SCRIPT_CACHE[key]

    provider = settings.llm_provider.strip().lower()
    api_key = ""
    base_url = ""
    models: list[str] = []

    if provider == "groq" and settings.groq_api_key and "your-groq" not in settings.groq_api_key:
        api_key = settings.groq_api_key
        base_url = "https://api.groq.com/openai/v1"
        models = list(
            dict.fromkeys(
                [
                    settings.groq_model,
                    "qwen/qwen3.8-27b",
                    "openai/gpt-oss-120b",
                ]
            )
        )
    elif provider == "openai" and settings.openai_api_key:
        api_key = settings.openai_api_key
        base_url = "https://api.openai.com/v1"
        models = [settings.openai_model]

    if not api_key:
        return AnchorScriptResponse(
            segments=_fallback_narrative_segments(request),
            provider_used="narrative-fallback",
        )

    stories_payload = [
        {
            "drop_id": s.drop_id,
            "source": s.source_label,
            "headline": s.title,
            "facts": s.bullets,
        }
        for s in request.stories[:10]
    ]
    user_prompt = (
        f"Briefing mode: {request.mode}\n"
        f"Total stories: {len(stories_payload)}\n"
        f"Stories JSON:\n{json.dumps(stories_payload, ensure_ascii=False)}"
    )

    headers = {
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json",
    }

    async with httpx.AsyncClient(timeout=20.0) as client:
        for model_name in models:
            payload: dict = {
                "model": model_name,
                "temperature": 0.45,
                "response_format": {"type": "json_object"},
                "messages": [
                    {"role": "system", "content": ANCHOR_SYSTEM_PROMPT},
                    {"role": "user", "content": user_prompt},
                ],
            }
            if model_name.startswith("openai/gpt-oss"):
                payload["reasoning_effort"] = "low"

            try:
                res = await client.post(
                    f"{base_url}/chat/completions",
                    headers=headers,
                    json=payload,
                )
                if res.status_code != 200:
                    logger.warning(
                        "Anchor script model %s returned %s",
                        model_name,
                        res.status_code,
                    )
                    continue

                data = res.json()
                raw_content = data["choices"][0]["message"]["content"]
                parsed = _extract_json_object(raw_content)
                raw_segments = parsed.get("segments") or []

                by_id = {
                    str(item.get("drop_id")): _clean_spoken_text(
                        item.get("anchor_script", "")
                    )
                    for item in raw_segments
                    if item.get("drop_id") and item.get("anchor_script")
                }

                fallback_map = {
                    seg.drop_id: seg.anchor_script
                    for seg in _fallback_narrative_segments(request)
                }

                final_segments = [
                    AnchorSegmentOutput(
                        drop_id=s.drop_id,
                        anchor_script=by_id.get(s.drop_id)
                        or fallback_map[s.drop_id],
                    )
                    for s in request.stories[:10]
                ]

                result = AnchorScriptResponse(
                    segments=final_segments,
                    provider_used=f"{provider}:{model_name}",
                )
                _SCRIPT_CACHE[key] = result
                if len(_SCRIPT_CACHE) > _MAX_CACHE_ENTRIES:
                    _SCRIPT_CACHE.popitem(last=False)
                return result
            except Exception as exc:
                logger.warning("Anchor script generation failed on %s: %s", model_name, exc)
                continue

    return AnchorScriptResponse(
        segments=_fallback_narrative_segments(request),
        provider_used="narrative-fallback",
    )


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


def _hash_drop_ids(drop_ids: list[str]) -> str:
    return hashlib.sha256(",".join(drop_ids).encode("utf-8")).hexdigest()


def _fallback_merged_briefing(drops: list[dict]) -> str:
    transitions = [
        "Welcome to Daily Drop. Leading today's tech briefing, ",
        "Moving over to our next story, ",
        "Meanwhile, across the tech world, ",
        "Also catching attention today, ",
        "And wrapping up today's briefing, ",
    ]
    parts: list[str] = []
    for idx, drop in enumerate(drops):
        title = _clean_spoken_text(drop.get("title", "")).rstrip(".")
        raw_bullets = drop.get("summary_bullets") or []
        clean_bullets = [
            _clean_spoken_text(
                re.sub(
                    r"^(what happened|results?|key results?|impact|why it matters)\s*:\s*",
                    "",
                    str(b),
                    flags=re.IGNORECASE,
                )
            ).rstrip(".")
            for b in raw_bullets[:2]
            if str(b).strip()
        ]
        lead = transitions[min(idx, len(transitions) - 1)]
        body = f" {'. '.join(clean_bullets)}." if clean_bullets else ""
        parts.append(f"{lead}{title}.{body}")

    if len(parts) > 1:
        parts.append("That's your Daily Drop — stay sharp, and we'll see you next time.")
    return " ".join(parts).strip()


async def generate_merged_briefing_text(
    drops: list[dict],
    settings: Settings,
) -> tuple[str, str]:
    """Merges the provided top drops into one single broadcast script via LLM."""
    if not drops:
        return ("", "empty")

    provider = settings.llm_provider.strip().lower()
    api_key = ""
    base_url = ""
    models: list[str] = []

    if provider == "groq" and settings.groq_api_key and "your-groq" not in settings.groq_api_key:
        api_key = settings.groq_api_key
        base_url = "https://api.groq.com/openai/v1"
        models = list(
            dict.fromkeys(
                [
                    settings.groq_model,
                    "qwen/qwen3.8-27b",
                    "openai/gpt-oss-120b",
                ]
            )
        )
    elif provider == "openai" and settings.openai_api_key:
        api_key = settings.openai_api_key
        base_url = "https://api.openai.com/v1"
        models = [settings.openai_model]

    if not api_key:
        return (_fallback_merged_briefing(drops), "narrative-fallback")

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
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json",
    }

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
                res = await client.post(
                    f"{base_url}/chat/completions",
                    headers=headers,
                    json=payload,
                )
                if res.status_code != 200:
                    logger.warning(
                        "Merged briefing model %s returned %s",
                        model_name,
                        res.status_code,
                    )
                    continue

                data = res.json()
                raw_content = data["choices"][0]["message"]["content"]
                parsed = _extract_json_object(raw_content)
                script_text = _clean_spoken_text(parsed.get("script_text", ""))
                if len(script_text) >= 60:
                    return (script_text, f"{provider}:{model_name}")
            except Exception as exc:
                logger.warning("Merged briefing failed on %s: %s", model_name, exc)
                continue

    return (_fallback_merged_briefing(drops), "narrative-fallback")


async def generate_and_store_top_briefing(
    settings: Settings,
    *,
    force: bool = False,
) -> TopBriefingResponse:
    """Returns the pre-generated unified Top 5 AI briefing from Supabase.

    If new drops were published (source_hash changed) or force=True, regenerates
    the single merged broadcast script via AI and saves it to public.audio_briefings.
    """
    store = SupabaseStore(settings)
    top_drops = await store.get_latest_published_drops(limit=5)
    drop_ids = [str(row["id"]) for row in top_drops if row.get("id")]

    if not top_drops:
        existing = await store.get_latest_audio_briefing()
        if existing:
            return TopBriefingResponse(
                id=str(existing.get("id")),
                script_text=str(existing.get("script_text", "")),
                drop_ids=[str(i) for i in (existing.get("drop_ids") or [])],
                source_hash=str(existing.get("source_hash", "")),
                provider_used=str(existing.get("provider_used", "cached")),
                audio_url=existing.get("audio_url"),
                voice_name=str(existing.get("voice_name") or DEFAULT_ANCHOR_VOICE),
                word_timings=[
                    WordTimingItem.model_validate(item)
                    for item in (existing.get("word_timings") or [])
                ],
                created_at=existing.get("created_at"),
            )
        return TopBriefingResponse(script_text="", provider_used="empty")

    source_hash = _hash_drop_ids(drop_ids)

    if not force:
        existing = await store.get_latest_audio_briefing()
        if (
            existing
            and existing.get("source_hash") == source_hash
            and str(existing.get("script_text", "")).strip()
            and existing.get("audio_url")
        ):
            return TopBriefingResponse(
                id=str(existing.get("id")),
                script_text=str(existing["script_text"]).strip(),
                drop_ids=[str(i) for i in (existing.get("drop_ids") or drop_ids)],
                source_hash=source_hash,
                provider_used=str(existing.get("provider_used", "cached")),
                audio_url=existing.get("audio_url"),
                voice_name=str(existing.get("voice_name") or DEFAULT_ANCHOR_VOICE),
                word_timings=[
                    WordTimingItem.model_validate(item)
                    for item in (existing.get("word_timings") or [])
                ],
                created_at=existing.get("created_at"),
            )

    script_text, provider_used = await generate_merged_briefing_text(top_drops, settings)

    # Synthesize studio neural MP3 + exact word timestamps and upload to Supabase Storage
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

