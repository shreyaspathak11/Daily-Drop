import asyncio
import html
import logging

import httpx

from app.config.constants import (
    BACKUP_GROQ_MODEL,
    EDITORIAL_SOURCE_PRIORITY,
    GROQ_CHAT_COMPLETIONS_URL,
)
from app.config.settings import Settings
from app.models.crawler import CandidateStory
from app.models.editorial import EditorialDecision, EditorialFilterSummary, RejectionType
from app.services.prompt_loader_service import PromptLoaderService
from app.utils.readability_validator import validate_human_readability
from app.utils.story_similarity import (
    detect_deterministic_rejection,
    is_similar_headline,
)
from app.utils.text_cleaning import extract_json_object

logger = logging.getLogger("daily_drop.service.editorial_filter")


class EditorialFilterService:
    """Two-stage AI gatekeeper that removes duplicate, unnecessary, and mixed-info stories."""

    def __init__(
        self,
        settings: Settings,
        prompt_loader: PromptLoaderService | None = None,
    ) -> None:
        self.api_key = settings.groq_api_key
        self.models = list(dict.fromkeys([settings.groq_model, BACKUP_GROQ_MODEL]))
        self.prompt_loader = prompt_loader or PromptLoaderService()

    def _source_rank(self, story: CandidateStory) -> tuple[int, int]:
        return (EDITORIAL_SOURCE_PRIORITY.get(story.source, 0), story.score_hint)

    def _build_user_prompt(
        self,
        candidates: list[tuple[str, CandidateStory]],
        recent_titles: list[str],
    ) -> str:
        lines: list[str] = ["RECENT EXISTING DROPS (last 72h — reject duplicates of these):"]
        if recent_titles:
            for idx, title in enumerate(recent_titles[:40], start=1):
                lines.append(f"E{idx}. {title.strip()[:160]}")
        else:
            lines.append("(none)")

        lines.append("")
        lines.append("CANDIDATES TO EVALUATE:")
        for item_id, story in candidates:
            snippet = html.unescape(story.raw_content.strip()).replace("\n", " ")[:420]
            lines.append(
                f"- id: {item_id} | source: {story.source} | score: {story.score_hint} | "
                f"title: {story.title.strip()[:180]}"
            )
            if snippet:
                lines.append(f"  snippet: {snippet}")
        return "\n".join(lines)

    async def _evaluate_with_llm(
        self,
        candidates: list[tuple[str, CandidateStory]],
        recent_titles: list[str],
    ) -> tuple[dict[str, EditorialDecision], int]:
        if not candidates or not self.api_key or "your-groq" in self.api_key:
            return {}, 0

        system_prompt = self.prompt_loader.load("editorial_filter_prompt.md")
        user_prompt = self._build_user_prompt(candidates, recent_titles)
        headers = {
            "Authorization": f"Bearer {self.api_key}",
            "Content-Type": "application/json",
        }

        async with httpx.AsyncClient(timeout=28.0) as client:
            for model_name in self.models:
                payload: dict = {
                    "model": model_name,
                    "temperature": 0.1,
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
                        logger.warning("Editorial LLM HTTP error on %s: %s", model_name, exc)
                        break

                    if response.status_code == 429 and attempt == 0:
                        retry_after = float(response.headers.get("retry-after", "2.0") or "2.0")
                        await asyncio.sleep(min(4.0, max(1.2, retry_after)))
                        continue
                    break

                if response is None or not response.is_success:
                    continue

                try:
                    data = response.json()
                    content = data["choices"][0]["message"]["content"]
                    tokens_used = int(data.get("usage", {}).get("total_tokens", 0))
                    parsed = extract_json_object(content)
                    raw_decisions = parsed.get("decisions") or []

                    decisions_by_id: dict[str, EditorialDecision] = {}
                    for raw in raw_decisions:
                        if not isinstance(raw, dict) or not raw.get("id"):
                            continue
                        keep = bool(raw.get("keep", True))
                        raw_type = str(raw.get("rejection_type") or "none").strip().lower()
                        rejection_type: RejectionType = "none"
                        if not keep:
                            rejection_type = (
                                raw_type
                                if raw_type in ("duplicate", "unnecessary", "mixed_info")
                                else "unnecessary"
                            )
                        decisions_by_id[str(raw["id"])] = EditorialDecision(
                            id=str(raw["id"]),
                            keep=keep,
                            rejection_type=rejection_type,
                            reason=str(raw.get("reason") or "").strip()[:200],
                        )
                    return decisions_by_id, tokens_used
                except Exception as exc:
                    logger.warning("Editorial LLM parse error on %s: %s", model_name, exc)
                    continue

        logger.warning("Editorial LLM filter unavailable; falling back to deterministic stage only")
        return {}, 0

    async def filter_candidates(
        self,
        candidates: list[CandidateStory],
        recent_titles: list[str] | None = None,
        *,
        candidate_ids: list[str] | None = None,
    ) -> tuple[list[CandidateStory], EditorialFilterSummary]:
        """Filters candidates via deterministic rules + batched Groq semantic gatekeeper."""
        if not candidates:
            return [], EditorialFilterSummary()

        recent = [t.strip() for t in (recent_titles or []) if t and t.strip()]
        ids = candidate_ids or [f"c{idx + 1}" for idx in range(len(candidates))]
        indexed = list(zip(ids, candidates, strict=True))
        # Prioritize primary sources so intra-batch duplicates keep the highest-authority version.
        indexed.sort(key=lambda pair: self._source_rank(pair[1]), reverse=True)

        decisions: list[EditorialDecision] = []
        stage1_survivors: list[tuple[str, CandidateStory]] = []
        accepted_titles: list[str] = list(recent)

        for item_id, story in indexed:
            rule_hit = detect_deterministic_rejection(story.title, story.raw_content)
            if rule_hit is not None:
                rej_type, reason = rule_hit
                decisions.append(
                    EditorialDecision(
                        id=item_id,
                        keep=False,
                        rejection_type=rej_type,  # type: ignore[arg-type]
                        reason=reason,
                    )
                )
                continue

            if story.raw_content.strip():
                sentences = [
                    part.strip() for part in story.raw_content.split(" | ") if part.strip()
                ]
                if len(sentences) >= 2:
                    readable, readability_reason = validate_human_readability(
                        story.title,
                        sentences,
                    )
                    if not readable:
                        decisions.append(
                            EditorialDecision(
                                id=item_id,
                                keep=False,
                                rejection_type="mixed_info",
                                reason=f"Failed readability check: {readability_reason}",
                            )
                        )
                        continue

            dup_match = next(
                (
                    existing
                    for existing in accepted_titles
                    if is_similar_headline(story.title, existing)
                ),
                None,
            )
            if dup_match is not None:
                decisions.append(
                    EditorialDecision(
                        id=item_id,
                        keep=False,
                        rejection_type="duplicate",
                        reason=f"Similar to existing story: '{dup_match[:70]}'",
                    )
                )
                continue

            accepted_titles.append(story.title)
            stage1_survivors.append((item_id, story))

        # Stage 2: Semantic AI filter on all Stage 1 survivors in one fast batched call.
        llm_decisions, tokens_used = await self._evaluate_with_llm(stage1_survivors, recent)

        kept: list[CandidateStory] = []
        for item_id, story in stage1_survivors:
            decision = llm_decisions.get(item_id)
            if decision is None:
                decisions.append(
                    EditorialDecision(
                        id=item_id,
                        keep=True,
                        rejection_type="none",
                        reason="Passed editorial checks",
                    )
                )
                kept.append(story)
            else:
                decisions.append(decision)
                if decision.keep:
                    kept.append(story)

        duplicate_count = sum(
            1 for d in decisions if not d.keep and d.rejection_type == "duplicate"
        )
        unnecessary_count = sum(
            1 for d in decisions if not d.keep and d.rejection_type == "unnecessary"
        )
        mixed_info_count = sum(
            1 for d in decisions if not d.keep and d.rejection_type == "mixed_info"
        )
        rejected_count = duplicate_count + unnecessary_count + mixed_info_count

        summary = EditorialFilterSummary(
            total_evaluated=len(candidates),
            kept_count=len(kept),
            rejected_count=rejected_count,
            duplicate_count=duplicate_count,
            unnecessary_count=unnecessary_count,
            mixed_info_count=mixed_info_count,
            tokens_used=tokens_used,
            decisions=decisions,
        )
        logger.info(
            "Editorial filter complete: evaluated=%s kept=%s rejected=%s "
            "(duplicate=%s unnecessary=%s mixed_info=%s) tokens=%s",
            summary.total_evaluated,
            summary.kept_count,
            summary.rejected_count,
            summary.duplicate_count,
            summary.unnecessary_count,
            summary.mixed_info_count,
            summary.tokens_used,
        )
        return kept, summary
