import asyncio
import html
import json
import logging
import re
from abc import ABC, abstractmethod

import httpx

from app.config import Settings
from app.models.schemas import CandidateStory, CuratedDropOutput, LLMResult

logger = logging.getLogger("daily_drop.llm")

SYSTEM_PROMPT = """You are a sharp, plain-English tech news editor writing 60-second news shorts for Daily Drop (similar to Inshorts for AI & tech).
Write in SIMPLE, everyday English that anyone interested in technology can understand in 10 seconds — no academic jargon, no marketing fluff, no robotic phrasing.

Given a story's raw title, source, URL, and article content, return ONLY a valid JSON object with these exact keys:
- "headline": A crisp, clear, complete news headline (8 to 14 words, under 95 characters) in plain English.
  - Make it readable on a mobile screen.
  - NEVER cut off mid-word or end with "...".
  - Remove Reddit prefixes like "[r/LocalLLaMA]" or "[P]", remove trailing publisher tags like " - Reuters", and rewrite raw GitHub "owner/repo: ..." descriptions into a proper news headline (you may keep the project name cleanly, e.g. "Fast-Anything Tool Rewrites Only Your App's Slowest 5% in Rust").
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


def has_boilerplate_summary(bullets: list[str]) -> bool:
    """Returns True if any bullet is low-value filler instead of real news."""
    if len(bullets) < 2:
        return True
    cleaned = [re.sub(r"\s+", " ", str(b or "")).strip() for b in bullets if str(b or "").strip()]
    if len(cleaned) < 2:
        return True
    unique_lower = {b.lower() for b in cleaned}
    if len(unique_lower) < 2:
        return True
    if len(" ".join(cleaned)) < 75:
        return True
    joined = " ".join(cleaned).lower()
    return any(phrase in joined for phrase in _BOILERPLATE_PHRASES)

_LABEL_PREFIX_RE = re.compile(
    r"^(?:what\s+happened|the\s+news|results?|key\s+results?|impact|why\s+it\s+matters)\s*[:\-—]\s*",
    flags=re.IGNORECASE,
)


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
    if not candidate or len(candidate) < 12:
        candidate = html.unescape(str(fallback_title or "")).strip()
    candidate = re.sub(r"^\[[^\]]+\]\s*", "", candidate)
    candidate = re.sub(r"^\[[^\]]+\]\s*", "", candidate)
    candidate = re.sub(r"\s+-\s+(?:Reuters|Bloomberg|The Verge|TechCrunch|Wired|Ars Technica)$", "", candidate, flags=re.IGNORECASE)
    candidate = re.sub(r"\s+", " ", candidate).strip()
    if len(candidate) > 110:
        candidate = candidate[:107].rsplit(" ", 1)[0].rstrip(",;:-")
    return candidate


def _sanitize_output(parsed: dict, fallback_title: str) -> CuratedDropOutput:
    raw_bullets = parsed.get("summary_bullets") or []
    cleaned_bullets = [_clean_bullet_text(b) for b in raw_bullets if str(b).strip()]
    parsed["summary_bullets"] = cleaned_bullets
    parsed["headline"] = _clean_headline_text(parsed.get("headline", ""), fallback_title)
    return CuratedDropOutput.model_validate(parsed)


def _build_user_prompt(story: CandidateStory, squad_note: str | None = None) -> str:
    content_preview = html.unescape(story.raw_content.strip())[:2800]
    lines = [
        f"Raw Title: {story.title}",
        f"Source: {story.source}",
        f"URL: {story.url}",
    ]
    if story.score_hint:
        lines.append(f"Community Signal Score: {story.score_hint}")
    if squad_note:
        lines.append(f"Editor/Community Note: {squad_note}")
    if content_preview:
        lines.append(f"Article / Repo Context:\n{content_preview}")
    return "\n".join(lines)


def _extract_json_object(raw_text: str) -> dict:
    cleaned = raw_text.strip()
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*|\s*```$", "", cleaned, flags=re.DOTALL)
    start = cleaned.find("{")
    end = cleaned.rfind("}")
    if start != -1 and end != -1 and end > start:
        cleaned = cleaned[start : end + 1]
    return json.loads(cleaned)


class LLMProvider(ABC):
    @abstractmethod
    async def curate_story(
        self,
        story: CandidateStory,
        squad_note: str | None = None,
    ) -> LLMResult:
        """Rewrite headline, score, tag, and summarize a candidate story."""


class OpenAICompatibleProvider(LLMProvider):
    def __init__(
        self,
        api_key: str,
        model: str,
        base_url: str,
        provider_name: str = "openai",
        fallback_models: list[str] | None = None,
    ) -> None:
        self.api_key = api_key
        self.model = model
        self.base_url = base_url.rstrip("/")
        self.provider_name = provider_name
        self.models_to_try = list(dict.fromkeys([model, *(fallback_models or [])]))

    async def curate_story(
        self,
        story: CandidateStory,
        squad_note: str | None = None,
    ) -> LLMResult:
        headers = {
            "Authorization": f"Bearer {self.api_key}",
            "Content-Type": "application/json",
        }
        user_prompt = _build_user_prompt(story, squad_note)
        last_error: Exception | None = None

        async with httpx.AsyncClient(timeout=30.0) as client:
            for model_name in self.models_to_try:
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
                for attempt in range(3):
                    try:
                        response = await client.post(
                            f"{self.base_url}/chat/completions",
                            headers=headers,
                            json=payload,
                        )
                    except httpx.HTTPError as exc:
                        last_error = exc
                        break

                    if response.status_code == 400:
                        if "reasoning_effort" in payload:
                            payload.pop("reasoning_effort", None)
                            continue
                        if "response_format" in payload:
                            payload.pop("response_format", None)
                            continue

                    if response.status_code == 429:
                        if attempt < 1:
                            retry_after = float(response.headers.get("retry-after", "2.0") or "2.0")
                            await asyncio.sleep(min(4.0, max(1.2, retry_after)))
                            continue
                        last_error = httpx.HTTPStatusError(
                            f"429 rate limited on {model_name}",
                            request=response.request,
                            response=response,
                        )
                        break

                    break

                if response is None or not response.is_success:
                    if response is not None:
                        last_error = httpx.HTTPStatusError(
                            f"HTTP {response.status_code} on {model_name}: {response.text[:200]}",
                            request=response.request,
                            response=response,
                        )
                    continue

                try:
                    data = response.json()
                    content = data["choices"][0]["message"]["content"]
                    tokens_used = int(data.get("usage", {}).get("total_tokens", 0))
                    parsed = _extract_json_object(content)
                    output = _sanitize_output(parsed, story.title)
                    return LLMResult(
                        output=output,
                        tokens_used=tokens_used,
                        provider_used=f"{self.provider_name}:{model_name}",
                    )
                except Exception as exc:
                    last_error = exc
                    continue

        raise last_error or RuntimeError(f"All models failed for {self.provider_name}")


class GroqProvider(OpenAICompatibleProvider):
    def __init__(self, api_key: str, model: str) -> None:
        super().__init__(
            api_key=api_key,
            model=model,
            base_url="https://api.groq.com/openai/v1",
            provider_name="groq",
            fallback_models=["qwen/qwen3.8-27b", "openai/gpt-oss-120b"],
        )


class OpenAIProvider(OpenAICompatibleProvider):
    def __init__(self, api_key: str, model: str) -> None:
        super().__init__(
            api_key=api_key,
            model=model,
            base_url="https://api.openai.com/v1",
            provider_name="openai",
        )


class GeminiProvider(LLMProvider):
    def __init__(self, api_key: str, model: str) -> None:
        self.api_key = api_key
        self.model = model

    async def curate_story(
        self,
        story: CandidateStory,
        squad_note: str | None = None,
    ) -> LLMResult:
        url = (
            f"https://generativelanguage.googleapis.com/v1beta/models/"
            f"{self.model}:generateContent?key={self.api_key}"
        )
        payload = {
            "systemInstruction": {"parts": [{"text": SYSTEM_PROMPT}]},
            "contents": [{"parts": [{"text": _build_user_prompt(story, squad_note)}]}],
            "generationConfig": {
                "temperature": 0.25,
                "responseMimeType": "application/json",
            },
        }
        async with httpx.AsyncClient(timeout=30.0) as client:
            response = await client.post(url, json=payload)
            response.raise_for_status()
            data = response.json()

        content = data["candidates"][0]["content"]["parts"][0]["text"]
        usage = data.get("usageMetadata", {})
        tokens_used = int(usage.get("totalTokenCount", 0))
        parsed = _extract_json_object(content)
        output = _sanitize_output(parsed, story.title)
        return LLMResult(
            output=output,
            tokens_used=tokens_used,
            provider_used=f"gemini:{self.model}",
        )


class ExtractiveSummarizerProvider(LLMProvider):
    """Extracts clean takeaways from live scraped text when no remote LLM is available."""

    KEYWORD_TAGS = {
        "llm": "LLM",
        "gpt": "AI",
        "claude": "AI",
        "gemini": "AI",
        "agent": "AGENTS",
        "neural": "ML",
        "model": "AI",
        "transformer": "ML",
        "rust": "RUST",
        "python": "PYTHON",
        "typescript": "TYPESCRIPT",
        "javascript": "JS",
        "react": "WEB",
        "next.js": "WEB",
        "api": "API",
        "gpu": "INFRA",
        "cuda": "CUDA",
        "database": "DATABASES",
        "postgres": "POSTGRES",
        "sqlite": "SQLITE",
        "linux": "SYSTEMS",
        "kernel": "SYSTEMS",
        "compiler": "SYSTEMS",
        "security": "SECURITY",
        "github": "DEVTOOLS",
        "open source": "OSS",
        "arxiv": "ARXIV",
    }

    @staticmethod
    def _clean_sentence(text: str) -> str:
        text = html.unescape(text or "")
        text = re.sub(r"\[(?:…|\.\.\.|&#\d+;)\]", "", text)
        text = re.sub(r"\s+", " ", text).strip()
        if len(text) > 148:
            text = text[:145].rsplit(" ", 1)[0].rstrip(",;:") + "."
        if text and text[-1] not in ".!?":
            text += "."
        return text

    async def curate_story(
        self,
        story: CandidateStory,
        squad_note: str | None = None,
    ) -> LLMResult:
        clean_title = _clean_headline_text(story.title, story.title)
        haystack = f"{clean_title} {story.raw_content}".lower()
        tags = [
            tag for keyword, tag in self.KEYWORD_TAGS.items() if keyword in haystack
        ]
        source_default = {
            "hackernews": "HN",
            "arxiv": "ARXIV",
            "github": "GITHUB",
            "reddit": "REDDIT",
            "anthropic": "ANTHROPIC",
            "friend": "COMMUNITY",
            "rss": "AI NEWS",
        }.get(story.source, "TECH")
        unique_tags = list(dict.fromkeys(tags))[:3] or [source_default, "TECH"]

        cleaned_content = html.unescape(story.raw_content.strip())
        raw_sentences = [
            self._clean_sentence(s)
            for s in re.split(r"(?<=[.!?])\s+|\n+", cleaned_content)
            if len(s.strip()) >= 25
            and not re.match(r"^[#†*•\-\[]", s.strip())
            and not any(
                noise in s.lower()
                for noise in (
                    "previous message",
                    "next message",
                    "messages sorted by",
                    "subscribe",
                    "sign up",
                    "cookie",
                    "leaderboard",
                    "rank among",
                )
            )
        ]

        picked: list[str] = []
        for sentence in raw_sentences:
            if sentence not in picked and sentence.lower() != clean_title.lower():
                picked.append(sentence)
            if len(picked) == 3:
                break

        if squad_note and len(picked) < 3:
            cleaned_note = self._clean_sentence(squad_note)
            if cleaned_note and cleaned_note not in picked:
                picked.append(cleaned_note)

        if len(picked) < 2:
            raise ValueError(
                f"Insufficient readable article content to summarize '{clean_title}'."
            )

        if len(picked) == 2:
            picked = [self._clean_sentence(clean_title), picked[0], picked[1]]

        bullet_1, bullet_2, bullet_3 = picked[0], picked[1], picked[2]

        base_score = 74 + min(21, story.score_hint // 25)
        if any(k in haystack for k in ("ai", "llm", "agent", "benchmark", "release", "kernel")):
            base_score += 3
        score = min(97, max(62, base_score))

        estimated_tokens = max(180, len(story.raw_content.split()) * 2)
        output = CuratedDropOutput(
            headline=clean_title,
            ai_priority_score=score,
            tags=unique_tags,
            summary_bullets=[bullet_1, bullet_2, bullet_3],
        )
        return LLMResult(
            output=output,
            tokens_used=estimated_tokens,
            provider_used="extractive-fallback",
        )


class ResilientLLMProvider(LLMProvider):
    """Wraps a remote LLM provider with graceful fallback to extractive summarization."""

    def __init__(self, primary: LLMProvider, fallback: LLMProvider) -> None:
        self.primary = primary
        self.fallback = fallback

    async def curate_story(
        self,
        story: CandidateStory,
        squad_note: str | None = None,
    ) -> LLMResult:
        try:
            return await self.primary.curate_story(story, squad_note=squad_note)
        except Exception as exc:
            logger.warning("Primary LLM failed for '%s': %s", story.title[:60], exc)
            return await self.fallback.curate_story(story, squad_note=squad_note)


def create_llm_provider(settings: Settings) -> LLMProvider:
    fallback = ExtractiveSummarizerProvider()
    provider = settings.llm_provider.strip().lower()
    if provider == "groq" and settings.groq_api_key and "your-groq" not in settings.groq_api_key:
        return ResilientLLMProvider(
            GroqProvider(api_key=settings.groq_api_key, model=settings.groq_model),
            fallback,
        )
    if provider == "openai" and settings.openai_api_key:
        return ResilientLLMProvider(
            OpenAIProvider(api_key=settings.openai_api_key, model=settings.openai_model),
            fallback,
        )
    if provider == "gemini" and settings.gemini_api_key:
        return ResilientLLMProvider(
            GeminiProvider(api_key=settings.gemini_api_key, model=settings.gemini_model),
            fallback,
        )
    return fallback
