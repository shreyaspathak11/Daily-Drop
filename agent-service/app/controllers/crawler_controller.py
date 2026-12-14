import asyncio
from datetime import UTC, datetime
import logging
import uuid

from app.config.constants import ALL_CRAWLER_CHANNELS
from app.config.settings import Settings
from app.models.crawler import (
    AgentLogEntry,
    AgentRunSummary,
    CandidateStory,
    CuratedDropRecord,
    LiveFetchResponse,
    RunAgentRequest,
)
from app.services.article_scraper_service import ArticleScraperService
from app.services.crawlers.anthropic_crawler_service import AnthropicCrawlerService
from app.services.crawlers.arxiv_crawler_service import ArxivCrawlerService
from app.services.crawlers.gitradar_crawler_service import GitRadarCrawlerService
from app.services.crawlers.hackernews_crawler_service import HackerNewsCrawlerService
from app.services.crawlers.reddit_crawler_service import RedditCrawlerService
from app.services.crawlers.tech_feeds_crawler_service import TechFeedsCrawlerService
from app.services.crawlers.web_news_crawler_service import WebNewsCrawlerService
from app.services.editorial_filter_service import EditorialFilterService
from app.services.groq_curator_service import GroqCuratorService
from app.services.supabase_storage_service import SupabaseStorageService
from app.utils.readability_validator import validate_human_readability
from app.utils.url_utils import deduplicate_candidates, normalize_url

logger = logging.getLogger("daily_drop.controller.crawler")


class CrawlerController:
    """Orchestrates multi-channel crawling, deduplication, Groq curation, and Supabase draft storage."""

    def __init__(
        self,
        settings: Settings,
        storage: SupabaseStorageService | None = None,
        curator: GroqCuratorService | None = None,
        scraper: ArticleScraperService | None = None,
        editorial_filter: EditorialFilterService | None = None,
    ) -> None:
        self.settings = settings
        self.storage = storage or SupabaseStorageService(settings)
        self.curator = curator or GroqCuratorService(settings)
        self.scraper = scraper or ArticleScraperService()
        self.editorial_filter = editorial_filter or EditorialFilterService(settings)

    def _make_log(self, message: str, level: str = "info") -> AgentLogEntry:
        timestamp = datetime.now(UTC).strftime("%H:%M:%S")
        return AgentLogEntry(timestamp=timestamp, level=level, message=message)

    async def _run_channel(
        self,
        channel: str,
        limit: int,
    ) -> tuple[str, list[CandidateStory], str | None]:
        try:
            if channel == "hackernews":
                return (
                    channel,
                    await HackerNewsCrawlerService(self.scraper).fetch(limit=limit),
                    None,
                )
            if channel == "arxiv":
                # Keep research papers selective (max 3 per crawl) so global tech news dominates.
                return channel, await ArxivCrawlerService().fetch(limit=min(limit, 3)), None
            if channel == "gitradar":
                return (
                    channel,
                    await GitRadarCrawlerService(self.settings.github_token).fetch(limit=limit),
                    None,
                )
            if channel == "reddit":
                return channel, await RedditCrawlerService(self.scraper).fetch(limit=limit), None
            if channel == "anthropic":
                return channel, await AnthropicCrawlerService(self.scraper).fetch(limit=limit), None
            if channel == "tech_feeds":
                return (
                    channel,
                    await TechFeedsCrawlerService(self.scraper).fetch(limit=max(limit, 12)),
                    None,
                )
            if channel == "web_news":
                return (
                    channel,
                    await WebNewsCrawlerService(self.settings, self.scraper).fetch(
                        limit=max(limit, 10)
                    ),
                    None,
                )
            return channel, [], f"Unknown crawler channel '{channel}'"
        except Exception as exc:
            logger.warning("Crawler '%s' failed: %s", channel, exc)
            return channel, [], str(exc)

    async def _curate_and_store(
        self,
        story: CandidateStory,
        sem: asyncio.Semaphore,
    ) -> tuple[CuratedDropRecord | None, int, str | None]:
        async with sem:
            try:
                enriched = story
                if len(story.raw_content.strip()) < 220 and story.url.startswith("http"):
                    _, scraped_text, scraped_img = await self.scraper.scrape_article(story.url)
                    if scraped_text or (scraped_img and not story.og_image_url):
                        combined = "\n".join(
                            part
                            for part in (story.raw_content.strip(), scraped_text.strip())
                            if part
                        )
                        enriched = story.model_copy(
                            update={
                                "raw_content": combined[:3500],
                                "og_image_url": story.og_image_url or scraped_img,
                            }
                        )

                if len(enriched.raw_content.strip()) < 90:
                    return None, 0, f"Skipped '{story.title[:48]}': insufficient article body"

                llm_result = await self.curator.curate_story(enriched)
                ai_headline = (llm_result.output.headline or enriched.title)[:200]
                is_readable, readability_issue = validate_human_readability(
                    ai_headline,
                    llm_result.output.summary_bullets,
                )
                if not is_readable:
                    return (
                        None,
                        llm_result.tokens_used,
                        f"Skipped '{story.title[:48]}': readability check failed ({readability_issue})",
                    )
                record = CuratedDropRecord(
                    title=ai_headline,
                    url=normalize_url(enriched.url),
                    source=enriched.source,
                    tags=llm_result.output.tags,
                    summary_bullets=llm_result.output.summary_bullets,
                    ai_priority_score=llm_result.output.ai_priority_score,
                    og_image_url=enriched.og_image_url,
                )
                await self.storage.insert_drop(
                    {
                        "title": record.title,
                        "url": record.url,
                        "source": record.source,
                        "tags": record.tags,
                        "summary_bullets": record.summary_bullets,
                        "ai_priority_score": record.ai_priority_score,
                        "og_image_url": record.og_image_url,
                        "status": "draft",
                    }
                )
                return record, llm_result.tokens_used, None
            except Exception as exc:
                logger.warning("Story skipped '%s': %s", story.title[:48], exc)
                return None, 0, f"Skipped '{story.title[:48]}': {exc}"

    async def fetch_live(self, payload: RunAgentRequest) -> LiveFetchResponse:
        run_id = await self.storage.create_agent_run(payload.agent)
        started_at = datetime.now(UTC).isoformat()
        limit = payload.limit_per_source or self.settings.max_candidates_per_fetcher
        targets = list(ALL_CRAWLER_CHANNELS) if payload.agent == "all" else [payload.agent]

        logger.info(
            "Crawl started: targets=%s limit=%s run_id=%s", ",".join(targets), limit, run_id
        )
        combined_logs: list[AgentLogEntry] = [
            self._make_log(f"Starting live news crawl for {', '.join(targets)}...")
        ]

        db_urls = await self.storage.get_existing_urls()
        known_urls = db_urls.union({normalize_url(u) for u in payload.existing_urls})
        recent_titles = await self.storage.get_recent_drop_titles()

        fetched_groups = await asyncio.gather(
            *[self._run_channel(target, limit) for target in targets]
        )

        per_agent_runs: list[AgentRunSummary] = []
        curated_drops: list[CuratedDropRecord] = []
        total_fetched = 0
        total_tokens = 0

        for target, stories, error in fetched_groups:
            agent_logs: list[AgentLogEntry] = []
            agent_tokens = 0

            if error:
                msg = f"Agent '{target}' encountered error: {error}"
                logger.error(msg)
                agent_logs.append(self._make_log(msg, level="error"))
                combined_logs.append(self._make_log(msg, level="error"))
                per_agent_runs.append(
                    AgentRunSummary(
                        id=str(uuid.uuid4()),
                        agent_name=target,  # type: ignore[arg-type]
                        status="failed",
                        stories_fetched=0,
                        tokens_used=0,
                        logs=agent_logs,
                        started_at=started_at,
                        finished_at=datetime.now(UTC).isoformat(),
                    )
                )
                continue

            total_fetched += len(stories)
            fresh = deduplicate_candidates(stories, known_urls)
            for item in fresh:
                known_urls.add(normalize_url(item.url))

            fetch_msg = f"Agent '{target}' crawled {len(stories)} live items ({len(fresh)} new after URL dedup)."
            logger.info(fetch_msg)
            agent_logs.append(self._make_log(fetch_msg, level="info"))
            combined_logs.append(self._make_log(fetch_msg, level="info"))

            filtered_stories, filter_summary = await self.editorial_filter.filter_candidates(
                fresh,
                recent_titles=recent_titles,
            )
            agent_tokens += filter_summary.tokens_used
            total_tokens += filter_summary.tokens_used

            if filter_summary.rejected_count > 0:
                filter_msg = (
                    f"Editorial filter for '{target}': kept {filter_summary.kept_count}/{filter_summary.total_evaluated} "
                    f"(dropped {filter_summary.duplicate_count} duplicate, "
                    f"{filter_summary.unnecessary_count} unnecessary, "
                    f"{filter_summary.mixed_info_count} mixed-info)."
                )
                logger.info(filter_msg)
                agent_logs.append(self._make_log(filter_msg, level="info"))
                combined_logs.append(self._make_log(filter_msg, level="info"))

            for kept_story in filtered_stories:
                recent_titles.append(kept_story.title)

            sem = asyncio.Semaphore(4)
            processed = await asyncio.gather(
                *[self._curate_and_store(story, sem) for story in filtered_stories]
            )

            saved_count = 0
            for record, tokens, warn_msg in processed:
                if record is not None:
                    curated_drops.append(record)
                    agent_tokens += tokens
                    total_tokens += tokens
                    saved_count += 1
                elif warn_msg:
                    agent_logs.append(self._make_log(warn_msg, level="warning"))
                    combined_logs.append(self._make_log(warn_msg, level="warning"))

            done_msg = f"Agent '{target}' curated {saved_count} stories ({agent_tokens} tokens)."
            logger.info(done_msg)
            agent_logs.append(self._make_log(done_msg, level="success"))
            combined_logs.append(self._make_log(done_msg, level="success"))

            per_agent_runs.append(
                AgentRunSummary(
                    id=str(uuid.uuid4()),
                    agent_name=target,  # type: ignore[arg-type]
                    status="success",
                    stories_fetched=len(stories),
                    tokens_used=agent_tokens,
                    logs=agent_logs,
                    started_at=started_at,
                    finished_at=datetime.now(UTC).isoformat(),
                )
            )

        curated_drops.sort(key=lambda d: d.ai_priority_score, reverse=True)
        finished_at = datetime.now(UTC).isoformat()
        overall_status = (
            "success" if any(r.status == "success" for r in per_agent_runs) else "failed"
        )

        if self.storage.enabled:
            await self.storage.update_agent_run(
                run_id,
                status=overall_status,
                stories_fetched=total_fetched,
                tokens_used=total_tokens,
                logs=combined_logs,
                finished=True,
            )

        logger.info(
            "Crawl finished: status=%s fetched=%s curated=%s tokens=%s",
            overall_status,
            total_fetched,
            len(curated_drops),
            total_tokens,
        )

        overall_run = AgentRunSummary(
            id=run_id,
            agent_name=payload.agent,
            status=overall_status,
            stories_fetched=total_fetched,
            tokens_used=total_tokens,
            logs=combined_logs,
            started_at=started_at,
            finished_at=finished_at,
        )
        return LiveFetchResponse(run=overall_run, agent_runs=per_agent_runs, drops=curated_drops)
