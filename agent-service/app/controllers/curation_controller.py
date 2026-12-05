import logging

from app.config.settings import Settings
from app.models.crawler import CandidateStory
from app.models.curation import (
    RewriteDropRequest,
    RewriteDropResponse,
    SummarizeUrlRequest,
    SummarizeUrlResponse,
)
from app.services.article_scraper_service import ArticleScraperService
from app.services.groq_curator_service import GroqCuratorService
from app.utils.url_utils import normalize_url

logger = logging.getLogger("daily_drop.controller.curation")


class CurationController:
    """Handles on-demand URL summarization and admin AI rewrite requests."""

    def __init__(
        self,
        settings: Settings,
        scraper: ArticleScraperService | None = None,
        curator: GroqCuratorService | None = None,
    ) -> None:
        self.scraper = scraper or ArticleScraperService()
        self.curator = curator or GroqCuratorService(settings)

    async def summarize_url(self, payload: SummarizeUrlRequest) -> SummarizeUrlResponse:
        logger.info("Summarizing submitted URL: %s", payload.url)
        scraped_title, readable_text, og_image_url = await self.scraper.scrape_article(payload.url)
        final_title = (payload.title or "").strip() or scraped_title

        story = CandidateStory(
            title=final_title,
            url=normalize_url(payload.url),
            source="friend",
            raw_content=readable_text or payload.squad_note or final_title,
            score_hint=80,
            og_image_url=og_image_url,
        )
        llm_result = await self.curator.curate_story(story, squad_note=payload.squad_note)
        ai_headline = (llm_result.output.headline or final_title)[:200]
        logger.info(
            "Summarized URL via %s (%s tokens)",
            llm_result.provider_used,
            llm_result.tokens_used,
        )

        return SummarizeUrlResponse(
            title=ai_headline,
            url=story.url,
            ai_priority_score=llm_result.output.ai_priority_score,
            tags=llm_result.output.tags,
            summary_bullets=llm_result.output.summary_bullets,
            tokens_used=llm_result.tokens_used,
            og_image_url=og_image_url,
        )

    async def rewrite_drop(self, payload: RewriteDropRequest) -> RewriteDropResponse:
        logger.info("Rewriting drop: title='%s' url=%s", payload.title[:60], payload.url)
        scraped_title, readable_text, og_image_url = await self.scraper.scrape_article(payload.url)
        context_parts = [readable_text.strip(), "\n".join(payload.existing_bullets).strip()]
        combined_context = "\n\n".join(part for part in context_parts if part) or payload.title

        story = CandidateStory(
            title=payload.title or scraped_title,
            url=normalize_url(payload.url),
            source=payload.source,
            raw_content=combined_context[:3500],
            score_hint=82,
            og_image_url=og_image_url,
        )
        llm_result = await self.curator.curate_story(story)
        ai_headline = (llm_result.output.headline or payload.title)[:200]
        logger.info(
            "Rewrote drop via %s (%s tokens)",
            llm_result.provider_used,
            llm_result.tokens_used,
        )

        return RewriteDropResponse(
            title=ai_headline,
            ai_priority_score=llm_result.output.ai_priority_score,
            tags=llm_result.output.tags,
            summary_bullets=llm_result.output.summary_bullets,
            tokens_used=llm_result.tokens_used,
            provider_used=llm_result.provider_used,
            og_image_url=og_image_url,
        )
