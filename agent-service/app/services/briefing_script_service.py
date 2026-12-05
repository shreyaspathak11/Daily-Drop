import json
import logging

import httpx

from app.config.constants import BACKUP_GROQ_MODEL, GROQ_CHAT_COMPLETIONS_URL
from app.config.settings import Settings
from app.services.prompt_loader_service import PromptLoaderService
from app.utils.text_cleaning import clean_spoken_text, extract_json_object

logger = logging.getLogger("daily_drop.briefing")


class BriefingScriptService:
    """Merges the latest published drops into a unified TV-anchor spoken script via Groq."""

    def __init__(
        self,
        settings: Settings,
        prompt_loader: PromptLoaderService | None = None,
    ) -> None:
        self.api_key = settings.groq_api_key
        self.models = list(dict.fromkeys([settings.groq_model, BACKUP_GROQ_MODEL]))
        self.prompt_loader = prompt_loader or PromptLoaderService()

    async def generate_merged_script(self, drops: list[dict]) -> tuple[str, str]:
        if not drops:
            return ("", "empty")
        if not self.api_key or "your-groq" in self.api_key:
            raise RuntimeError("GROQ_API_KEY is not configured for audio briefing generation.")

        system_prompt = self.prompt_loader.load("top_briefing_prompt.md")
        stories_payload = [
            {
                "source": str(d.get("source", "tech")).upper(),
                "headline": clean_spoken_text(d.get("title", "")),
                "facts": [
                    clean_spoken_text(b)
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
            "Authorization": f"Bearer {self.api_key}",
            "Content-Type": "application/json",
        }

        async with httpx.AsyncClient(timeout=22.0) as client:
            for model_name in self.models:
                payload: dict = {
                    "model": model_name,
                    "temperature": 0.45,
                    "response_format": {"type": "json_object"},
                    "messages": [
                        {"role": "system", "content": system_prompt},
                        {"role": "user", "content": user_prompt},
                    ],
                }
                if model_name.startswith("openai/gpt-oss"):
                    payload["reasoning_effort"] = "low"

                try:
                    res = await client.post(
                        GROQ_CHAT_COMPLETIONS_URL,
                        headers=headers,
                        json=payload,
                    )
                    if res.status_code != 200:
                        logger.warning("Briefing model %s returned %s", model_name, res.status_code)
                        continue
                    data = res.json()
                    parsed = extract_json_object(data["choices"][0]["message"]["content"])
                    script_text = clean_spoken_text(parsed.get("script_text", ""))
                    if len(script_text) >= 60:
                        return (script_text, f"groq:{model_name}")
                except Exception as exc:
                    logger.warning("Briefing generation failed on %s: %s", model_name, exc)

        raise RuntimeError("Groq failed to generate merged audio briefing script.")
