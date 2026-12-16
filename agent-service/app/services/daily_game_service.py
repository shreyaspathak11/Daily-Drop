import json
import logging

import httpx

from app.config.constants import (
    BACKUP_GROQ_MODEL,
    DEFAULT_GROQ_MODEL,
    GROQ_CHAT_COMPLETIONS_URL,
)
from app.config.settings import Settings
from app.models.game import DailyGamePayload, GameRound
from app.services.prompt_loader_service import PromptLoaderService
from app.utils.text_cleaning import extract_json_object

logger = logging.getLogger("daily_drop.service.daily_game")


class DailyGameService:
    """Generates once-per-day Catch the Drop Fact-vs-Myth rounds from today's top published stories."""

    def __init__(
        self,
        settings: Settings,
        prompt_loader: PromptLoaderService | None = None,
    ) -> None:
        self.settings = settings
        self.prompt_loader = prompt_loader or PromptLoaderService()

    def _build_fallback_rounds(self, stories: list[dict]) -> list[GameRound]:
        rounds: list[GameRound] = []
        for idx, story in enumerate(stories[:5]):
            title = str(story.get("title") or "").strip()
            bullets = story.get("summary_bullets") or []
            first_bullet = (
                str(bullets[0]).strip() if isinstance(bullets, list) and bullets else title
            )
            tags = story.get("tags") or []
            tag = str(tags[0]).upper()[:16] if isinstance(tags, list) and tags else "TECH"
            drop_id = str(story.get("id") or "") or None

            if not title:
                continue

            rounds.append(
                GameRound(
                    id=f"r{len(rounds) + 1}",
                    claim=title[:92],
                    is_real=True,
                    explanation=first_bullet[:180]
                    or f"Reported today in Daily Drop: {title[:120]}",
                    drop_id=drop_id,
                    source_tag=tag,
                )
            )
            if idx in (1, 3) and len(rounds) < 6:
                rounds.append(
                    GameRound(
                        id=f"r{len(rounds) + 1}",
                        claim=f"Rumor: {tag} teams announced a complete shutdown of today's launch",
                        is_real=False,
                        explanation=f"False — the actual news was: {first_bullet[:145]}",
                        drop_id=drop_id,
                        source_tag=tag,
                    )
                )
            if len(rounds) >= 6:
                break

        return rounds[:6]

    async def generate_daily_rounds(
        self,
        stories: list[dict],
    ) -> tuple[str, list[GameRound], str]:
        if not stories:
            return "Catch the Drop", [], "empty"

        fallback = self._build_fallback_rounds(stories)
        if not self.settings.groq_api_key:
            return "Catch the Drop", fallback, "deterministic:no-key"

        system_prompt = self.prompt_loader.load("daily_game_prompt.md")
        story_payload = [
            {
                "id": str(s.get("id", "")),
                "title": str(s.get("title", ""))[:180],
                "source": str(s.get("source", "rss")),
                "tags": (s.get("tags") or [])[:3],
                "summary_bullets": (s.get("summary_bullets") or [])[:3],
            }
            for s in stories[:5]
        ]
        user_prompt = (
            "Generate today's 6-round Catch the Drop game from these published stories:\n"
            f"{json.dumps(story_payload, ensure_ascii=False)}"
        )

        valid_ids = {str(s.get("id", "")) for s in stories if s.get("id")}
        models = [self.settings.groq_model or DEFAULT_GROQ_MODEL, BACKUP_GROQ_MODEL]

        async with httpx.AsyncClient(timeout=20.0) as client:
            for model in dict.fromkeys(models):
                try:
                    response = await client.post(
                        GROQ_CHAT_COMPLETIONS_URL,
                        headers={
                            "Authorization": f"Bearer {self.settings.groq_api_key}",
                            "Content-Type": "application/json",
                        },
                        json={
                            "model": model,
                            "temperature": 0.45,
                            "max_tokens": 1100,
                            "response_format": {"type": "json_object"},
                            "messages": [
                                {"role": "system", "content": system_prompt},
                                {"role": "user", "content": user_prompt},
                            ],
                        },
                    )
                    response.raise_for_status()
                    content = response.json()["choices"][0]["message"]["content"]
                    parsed = DailyGamePayload.model_validate(extract_json_object(content))
                    cleaned_rounds: list[GameRound] = []
                    for idx, r in enumerate(parsed.rounds[:6]):
                        drop_id = r.drop_id if r.drop_id in valid_ids else None
                        cleaned_rounds.append(
                            GameRound(
                                id=f"r{idx + 1}",
                                claim=r.claim.strip()[:120],
                                is_real=bool(r.is_real),
                                explanation=r.explanation.strip()[:200],
                                drop_id=drop_id,
                                source_tag=(r.source_tag or "TECH").strip().upper()[:18],
                            )
                        )
                    has_real = any(r.is_real for r in cleaned_rounds)
                    has_fake = any(not r.is_real for r in cleaned_rounds)
                    if len(cleaned_rounds) >= 4 and has_real and has_fake:
                        return parsed.title or "Catch the Drop", cleaned_rounds, f"groq:{model}"
                except Exception as exc:
                    logger.warning("DailyGameService model '%s' failed: %s", model, exc)

        return "Catch the Drop", fallback, "deterministic:fallback"
