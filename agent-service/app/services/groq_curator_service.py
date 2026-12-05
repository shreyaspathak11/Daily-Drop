import asyncio
import html

import httpx

from app.config.constants import BACKUP_GROQ_MODEL, GROQ_CHAT_COMPLETIONS_URL
from app.config.settings import Settings
from app.models.crawler import CandidateStory
from app.models.curation import CuratedDropOutput, LLMResult
from app.services.prompt_loader_service import PromptLoaderService
from app.utils.text_cleaning import (
    clean_bullet_text,
    clean_headline_text,
    extract_json_object,
)


class GroqCuratorService:
    """Rewrites raw news stories and papers into 3-sentence Daily Drop shorts via Groq."""

    def __init__(
        self,
        settings: Settings,
        prompt_loader: PromptLoaderService | None = None,
    ) -> None:
        self.api_key = settings.groq_api_key
        self.models = list(dict.fromkeys([settings.groq_model, BACKUP_GROQ_MODEL]))
        self.prompt_loader = prompt_loader or PromptLoaderService()

    def _build_user_prompt(self, story: CandidateStory, squad_note: str | None = None) -> str:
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

    async def curate_story(
        self,
        story: CandidateStory,
        squad_note: str | None = None,
    ) -> LLMResult:
        if not self.api_key or "your-groq" in self.api_key:
            raise RuntimeError("GROQ_API_KEY is not configured.")

        system_prompt = self.prompt_loader.load("story_curation_prompt.md")
        user_prompt = self._build_user_prompt(story, squad_note)
        headers = {
            "Authorization": f"Bearer {self.api_key}",
            "Content-Type": "application/json",
        }
        last_error: Exception | None = None

        async with httpx.AsyncClient(timeout=30.0) as client:
            for model_name in self.models:
                payload: dict = {
                    "model": model_name,
                    "temperature": 0.25,
                    "response_format": {"type": "json_object"},
                    "messages": [
                        {"role": "system", "content": system_prompt},
                        {"role": "user", "content": user_prompt},
                    ],
                }
                if model_name.startswith("openai/gpt-oss"):
                    payload["reasoning_effort"] = "low"

                response: httpx.Response | None = None
                for attempt in range(2):
                    try:
                        response = await client.post(
                            GROQ_CHAT_COMPLETIONS_URL,
                            headers=headers,
                            json=payload,
                        )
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
                    parsed = extract_json_object(content)
                    parsed["summary_bullets"] = [
                        clean_bullet_text(b)
                        for b in (parsed.get("summary_bullets") or [])
                        if str(b).strip()
                    ]
                    parsed["headline"] = clean_headline_text(
                        parsed.get("headline", ""),
                        story.title,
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
