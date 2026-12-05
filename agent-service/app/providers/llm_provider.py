import asyncio
import html
import json
import re

import httpx

from app.config import Settings
from app.models.schemas import CandidateStory, CuratedDropOutput, LLMResult

GROQ_CHAT_URL = "https://api.groq.com/openai/v1/chat/completions"

SYSTEM_PROMPT = """You are a sharp, plain-English tech news editor writing 60-second news shorts for Daily Drop (similar to Inshorts for AI & tech).
Write in SIMPLE, everyday English that anyone interested in technology can understand in 10 seconds — no academic jargon, no marketing fluff, no robotic phrasing.

Given a story's raw title, source, URL, and article content, return ONLY a valid JSON object with these exact keys:
- "headline": A crisp, clear, complete news headline (8 to 14 words, under 95 characters) in plain English.
  - Make it readable on a mobile screen.
  - NEVER cut off mid-word or end with "...".
  - Remove Reddit prefixes like "[r/LocalLLaMA]" or "[P]", remove trailing publisher tags like " - Reuters", and rewrite raw GitHub "owner/repo: ..." descriptions into a proper news headline.
- "ai_priority_score": integer 0-100 reflecting how important and interesting this story is for builders and tech enthusiasts.
- "tags": array of 1 to 3 short uppercase tags without # (e.g. ["AI", "RUST", "TOOLS"]).
- "summary_bullets": array of EXACTLY 3 clear, simple, complete plain-English sentences:
  - Sentence 1: Explain clearly WHAT HAPPENED (the launch, tool, event, or announcement).
  - Sentence 2: Give the concrete RESULTS, key features, facts, or numbers from the story.
  - Sentence 3: Explain the real-world IMPACT (why it matters for developers, companies, or everyday users).

Strict rules:
- Do NOT start bullets with labels like "What happened:", "Results:", or "Impact:" — write natural, direct sentences.
- If the story is a research paper (source: "arxiv"), translate it into an exciting, plain-English tech news short: explain what the researchers built or discovered, the concrete benchmark or breakthrough, and how it helps developers or users in the real world.
- Keep each bullet under 150 characters and completely self-contained.
- NEVER write filler like "Read the full article", "Published on...", "Visit the link", "Open the original source", "Key details highlight", or include raw HTML entities like &#8230;.
- Output ONLY valid JSON with no markdown code fences."""

_BOILERPLATE_PHRASES = (
    "published on ",
    "read the full ",
    "open the original source",
    "full benchmarks and implementation details",
    "early details highlight",
    "key details highlight",
    "visit the link",
    "click to read",
    "this shift could shape how developers",
    "could influence how developers and tech teams build next",
)

_LABEL_PREFIX_RE = re.compile(
    r"^(?:what\s+happened|the\s+news|results?|key\s+results?|impact|why\s+it\s+matters)\s*[:\-—]\s*",
    flags=re.IGNORECASE,
)


def has_boilerplate_summary(bullets: list[str]) -> bool:
    """Returns True if any bullet is low-value filler instead of real news."""
    cleaned = [re.sub(r"\s+", " ", str(b or "")).strip() for b in bullets if str(b or "").strip()]
    if len(cleaned) < 2 or len({b.lower() for b in cleaned}) < 2:
        return True
    joined = " ".join(cleaned)
    if len(joined) < 75:
        return True
    lower_joined = joined.lower()
    return any(phrase in lower_joined for phrase in _BOILERPLATE_PHRASES)


def _clean_bullet_text(text: str) -> str:
    cleaned = html.unescape(str(text or "")).strip()
    cleaned = re.sub(r"\[(?:…|\.\.\.|&#\d+;)\]", "", cleaned)
    cleaned = _LABEL_PREFIX_RE.sub("", cleaned).strip()
    cleaned = re.sub(r"\s+", " ", cleaned)
    if cleaned and cleaned[-1] not in ".!?":
        cleaned += "."
    return cleaned


def _clean_headline_text(headline: str, fallback_title: str) -> str:
    candidate = html.unescape(str(headline or "")).strip().strip('"').strip("'")
    if len(candidate) < 12:
        candidate = html.unescape(str(fallback_title or "")).strip()
    candidate = re.sub(r"^(?:\[[^\]]+\]\s*)+", "", candidate)
    candidate = re.sub(
        r"\s+-\s+(?:Reuters|Bloomberg|The Verge|TechCrunch|Wired|Ars Technica)$",
        "",
        candidate,
        flags=re.IGNORECASE,
    )
    candidate = re.sub(r"\s+", " ", candidate).strip()
    if len(candidate) > 110:
        candidate = candidate[:107].rsplit(" ", 1)[0].rstrip(",;:-")
    return candidate


def _extract_json_object(raw_text: str) -> dict:
    cleaned = raw_text.strip()
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*|\s*```$", "", cleaned, flags=re.DOTALL)
    start, end = cleaned.find("{"), cleaned.rfind("}")
    if start != -1 and end > start:
        cleaned = cleaned[start : end + 1]
    return json.loads(cleaned)


def _build_user_prompt(story: CandidateStory, squad_note: str | None = None) -> str:
    lines = [
        f"Raw Title: {story.title}",
        f"Source: {story.source}",
        f"URL: {story.url}",
    ]
    if story.score_hint:
        lines.append(f"Community Signal Score: {story.score_hint}")
    if squad_note:
        lines.append(f"Editor/Community Note: {squad_note}")
    content_preview = html.unescape(story.raw_content.strip())[:2800]
    if content_preview:
        lines.append(f"Article / Repo Context:\n{content_preview}")
    return "\n".join(lines)


class GroqCurator:
    """Rewrites raw tech news & papers into clean 3-sentence Daily Drop shorts via Groq."""

    def __init__(self, api_key: str, model: str) -> None:
        self.api_key = api_key
        self.models = list(dict.fromkeys([model, "openai/gpt-oss-120b"]))

    async def curate_story(
        self,
        story: CandidateStory,
        squad_note: str | None = None,
    ) -> LLMResult:
        if not self.api_key or "your-groq" in self.api_key:
            raise RuntimeError("GROQ_API_KEY is not configured.")

        headers = {
            "Authorization": f"Bearer {self.api_key}",
            "Content-Type": "application/json",
        }
        user_prompt = _build_user_prompt(story, squad_note)
        last_error: Exception | None = None

        async with httpx.AsyncClient(timeout=30.0) as client:
            for model_name in self.models:
                payload: dict = {
                    "model": model_name,
                    "temperature": 0.25,
                    "response_format": {"type": "json_object"},
                    "messages": [
                        {"role": "system", "content": SYSTEM_PROMPT},
                        {"role": "user", "content": user_prompt},
                    ],
                }
                if model_name.startswith("openai/gpt-oss"):
                    payload["reasoning_effort"] = "low"

                response: httpx.Response | None = None
                for attempt in range(2):
                    try:
                        response = await client.post(GROQ_CHAT_URL, headers=headers, json=payload)
                    except httpx.HTTPError as exc:
                        last_error = exc
                        break

                    if response.status_code == 429 and attempt == 0:
                        retry_after = float(response.headers.get("retry-after", "2.0") or "2.0")
                        await asyncio.sleep(min(4.0, max(1.2, retry_after)))
                        continue
                    break

                if response is None or not response.is_success:
                    if response is not None:
                        last_error = httpx.HTTPStatusError(
                            f"HTTP {response.status_code} on {model_name}: {response.text[:160]}",
                            request=response.request,
                            response=response,
                        )
                    continue

                try:
                    data = response.json()
                    content = data["choices"][0]["message"]["content"]
                    tokens_used = int(data.get("usage", {}).get("total_tokens", 0))
                    parsed = _extract_json_object(content)
                    parsed["summary_bullets"] = [
                        _clean_bullet_text(b)
                        for b in (parsed.get("summary_bullets") or [])
                        if str(b).strip()
                    ]
                    parsed["headline"] = _clean_headline_text(
                        parsed.get("headline", ""), story.title
                    )
                    output = CuratedDropOutput.model_validate(parsed)
                    return LLMResult(
                        output=output,
                        tokens_used=tokens_used,
                        provider_used=f"groq:{model_name}",
                    )
                except Exception as exc:
                    last_error = exc
                    continue

        raise last_error or RuntimeError("Groq curation failed for all configured models.")


def create_llm_provider(settings: Settings) -> GroqCurator:
    return GroqCurator(api_key=settings.groq_api_key, model=settings.groq_model)
