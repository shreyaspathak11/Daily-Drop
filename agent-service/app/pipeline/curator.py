import asyncio
from datetime import datetime, timezone
import logging
import uuid

import httpx

from app.config import Settings
from app.fetchers.anthropic import fetch_anthropic_news
from app.fetchers.arxiv import fetch_arxiv_papers
from app.fetchers.gitradar import fetch_gitradar_repos
from app.fetchers.hackernews import fetch_hackernews_stories
from app.fetchers.html_scraper import scrape_article_context
from app.fetchers.reddit import fetch_reddit_stories
from app.fetchers.tech_feeds import fetch_tech_feed_stories
from app.fetchers.web_news import fetch_web_news_stories
from app.models.schemas import (
    AgentLogEntry,
    AgentName,
    AgentRunSummary,
    CandidateStory,
    CuratedDropRecord,
    LiveFetchResponse,
    PublishScheduledResponse,
    RewriteDropRequest,
    RewriteDropResponse,
    SummarizeUrlRequest,
    SummarizeUrlResponse,
)
from app.providers.llm_provider import create_llm_provider, has_boilerplate_summary
from app.services.anchor_narrator import generate_and_store_top_briefing
from app.services.supabase_client import SupabaseStore

logger = logging.getLogger("daily_drop.curator")

ALL_CHANNELS: list[str] = [
    "anthropic",
    "reddit",
    "tech_feeds",
    "web_news",
    "hackernews",
    "gitradar",
    "arxiv",
]


def normalize_url(url: str) -> str:
    return url.strip().rstrip("/")


def deduplicate_candidates(
    candidates: list[CandidateStory],
    existing_urls: set[str],
) -> list[CandidateStory]:
    seen = {normalize_url(u) for u in existing_urls}
    unique: list[CandidateStory] = []
    for story in candidates:
        key = normalize_url(story.url)
        if key and key not in seen:
            seen.add(key)
            unique.append(story)
    return unique


def _make_log(message: str, level: str = "info") -> AgentLogEntry:
    timestamp = datetime.now(timezone.utc).strftime("%H:%M:%S")
    return AgentLogEntry(timestamp=timestamp, level=level, message=message)


async def _run_single_fetcher(
    agent_name: str,
    limit: int,
    settings: Settings,
) -> tuple[str, list[CandidateStory], str | None]:
    try:
        if agent_name == "hackernews":
            return agent_name, await fetch_hackernews_stories(limit=limit), None
        if agent_name == "arxiv":
            return agent_name, await fetch_arxiv_papers(limit=max(limit, 8)), None
        if agent_name == "gitradar":
            return (
                agent_name,
                await fetch_gitradar_repos(limit=limit, github_token=settings.github_token),
                None,
            )
        if agent_name == "reddit":
            return agent_name, await fetch_reddit_stories(limit=limit), None
        if agent_name == "anthropic":
            return agent_name, await fetch_anthropic_news(limit=limit), None
        if agent_name == "tech_feeds":
            return agent_name, await fetch_tech_feed_stories(limit=max(limit, 8)), None
        if agent_name == "web_news":
            return agent_name, await fetch_web_news_stories(settings=settings, limit=max(limit, 6)), None
        return agent_name, [], f"Unknown agent '{agent_name}'"
    except Exception as exc:
        logger.warning("Fetcher '%s' failed: %s", agent_name, exc)
        return agent_name, [], str(exc)


async def fetch_and_curate_live(
    agent_name: AgentName,
    settings: Settings,
    existing_urls: list[str] | None = None,
    limit_per_source: int | None = None,
    run_id: str | None = None,
) -> LiveFetchResponse:
    store = SupabaseStore(settings)
    llm = create_llm_provider(settings)
    started_at = datetime.now(timezone.utc).isoformat()
    effective_run_id = run_id or str(uuid.uuid4())
    limit = limit_per_source or settings.max_candidates_per_fetcher

    targets = ALL_CHANNELS if agent_name == "all" else [agent_name]
    logger.info("Crawl started: targets=%s limit=%s run_id=%s", ",".join(targets), limit, effective_run_id)

    combined_logs: list[AgentLogEntry] = [
        _make_log(f"Starting live news crawl for {', '.join(targets)}...")
    ]

    db_urls = await store.get_existing_urls()
    known_urls = db_urls.union({normalize_url(u) for u in (existing_urls or [])})

    fetched_groups = await asyncio.gather(
        *[_run_single_fetcher(target, limit, settings) for target in targets]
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
            agent_logs.append(_make_log(msg, level="error"))
            combined_logs.append(_make_log(msg, level="error"))
            per_agent_runs.append(
                AgentRunSummary(
                    id=str(uuid.uuid4()),
                    agent_name=target,  # type: ignore[arg-type]
                    status="failed",
                    stories_fetched=0,
                    tokens_used=0,
                    logs=agent_logs,
                    started_at=started_at,
                    finished_at=datetime.now(timezone.utc).isoformat(),
                )
            )
            continue

        total_fetched += len(stories)
        fresh = deduplicate_candidates(stories, known_urls)
        for item in fresh:
            known_urls.add(normalize_url(item.url))

        fetch_msg = f"Agent '{target}' crawled {len(stories)} live items ({len(fresh)} new after dedup)."
        logger.info(fetch_msg)
        agent_logs.append(_make_log(fetch_msg, level="info"))
        combined_logs.append(_make_log(fetch_msg, level="info"))

        sem = asyncio.Semaphore(2)

        async def process_story(story: CandidateStory) -> tuple[CuratedDropRecord | None, int, str | None]:
            async with sem:
                try:
                    enriched_story = story
                    if len(story.raw_content.strip()) < 220 and story.url.startswith("http"):
                        _, scraped_text, scraped_img = await scrape_article_context(story.url)
                        if scraped_text or (scraped_img and not story.og_image_url):
                            combined = "\n".join(
                                part for part in (story.raw_content.strip(), scraped_text.strip()) if part
                            )
                            enriched_story = story.model_copy(
                                update={
                                    "raw_content": combined[:3500],
                                    "og_image_url": story.og_image_url or scraped_img,
                                }
                            )

                    if len(enriched_story.raw_content.strip()) < 90:
                        return None, 0, f"Skipped '{story.title[:48]}': insufficient article body"

                    llm_result = await llm.curate_story(enriched_story)
                    if has_boilerplate_summary(llm_result.output.summary_bullets):
                        return (
                            None,
                            llm_result.tokens_used,
                            f"Skipped '{story.title[:48]}': low-quality boilerplate summary",
                        )

                    ai_headline = (llm_result.output.headline or enriched_story.title)[:200]
                    record = CuratedDropRecord(
                        title=ai_headline,
                        url=normalize_url(enriched_story.url),
                        source=enriched_story.source,
                        tags=llm_result.output.tags,
                        summary_bullets=llm_result.output.summary_bullets,
                        ai_priority_score=llm_result.output.ai_priority_score,
                        og_image_url=enriched_story.og_image_url,
                    )
                    await store.insert_drop(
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

        processed = await asyncio.gather(*[process_story(s) for s in fresh])
        saved_for_agent = 0
        for record, tokens, warn_msg in processed:
            if record is not None:
                curated_drops.append(record)
                agent_tokens += tokens
                total_tokens += tokens
                saved_for_agent += 1
            elif warn_msg:
                agent_logs.append(_make_log(warn_msg, level="warning"))
                combined_logs.append(_make_log(warn_msg, level="warning"))

        done_msg = f"Agent '{target}' curated {saved_for_agent} stories ({agent_tokens} tokens)."
        logger.info(done_msg)
        agent_logs.append(_make_log(done_msg, level="success"))
        combined_logs.append(_make_log(done_msg, level="success"))

        per_agent_runs.append(
            AgentRunSummary(
                id=str(uuid.uuid4()),
                agent_name=target,  # type: ignore[arg-type]
                status="success",
                stories_fetched=len(stories),
                tokens_used=agent_tokens,
                logs=agent_logs,
                started_at=started_at,
                finished_at=datetime.now(timezone.utc).isoformat(),
            )
        )

    curated_drops.sort(key=lambda d: d.ai_priority_score, reverse=True)
    finished_at = datetime.now(timezone.utc).isoformat()
    overall_status = "success" if any(r.status == "success" for r in per_agent_runs) else "failed"

    if store.enabled:
        await store.update_agent_run(
            effective_run_id,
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
        id=effective_run_id,
        agent_name=agent_name,
        status=overall_status,
        stories_fetched=total_fetched,
        tokens_used=total_tokens,
        logs=combined_logs,
        started_at=started_at,
        finished_at=finished_at,
    )

    return LiveFetchResponse(run=overall_run, agent_runs=per_agent_runs, drops=curated_drops)


async def summarize_friend_url(
    request: SummarizeUrlRequest,
    settings: Settings,
) -> SummarizeUrlResponse:
    logger.info("Summarizing submitted URL: %s", request.url)
    scraped_title, readable_text, og_image_url = await scrape_article_context(request.url)
    final_title = (request.title or "").strip() or scraped_title

    story = CandidateStory(
        title=final_title,
        url=normalize_url(request.url),
        source="friend",
        raw_content=readable_text or request.squad_note or final_title,
        score_hint=80,
        og_image_url=og_image_url,
    )
    llm = create_llm_provider(settings)
    llm_result = await llm.curate_story(story, squad_note=request.squad_note)
    ai_headline = (llm_result.output.headline or final_title)[:200]
    logger.info("Summarized URL via %s (%s tokens)", llm_result.provider_used, llm_result.tokens_used)

    return SummarizeUrlResponse(
        title=ai_headline,
        url=story.url,
        ai_priority_score=llm_result.output.ai_priority_score,
        tags=llm_result.output.tags,
        summary_bullets=llm_result.output.summary_bullets,
        tokens_used=llm_result.tokens_used,
        og_image_url=og_image_url,
    )


async def rewrite_existing_drop(
    request: RewriteDropRequest,
    settings: Settings,
) -> RewriteDropResponse:
    logger.info("Rewriting drop: title='%s' url=%s", request.title[:60], request.url)
    scraped_title, readable_text, og_image_url = await scrape_article_context(request.url)
    context_parts = [readable_text.strip(), "\n".join(request.existing_bullets).strip()]
    combined_context = "\n\n".join(part for part in context_parts if part) or request.title

    story = CandidateStory(
        title=request.title or scraped_title,
        url=normalize_url(request.url),
        source=request.source,
        raw_content=combined_context[:3500],
        score_hint=82,
        og_image_url=og_image_url,
    )
    llm = create_llm_provider(settings)
    llm_result = await llm.curate_story(story)
    ai_headline = (llm_result.output.headline or request.title)[:200]
    logger.info("Rewrote drop via %s (%s tokens)", llm_result.provider_used, llm_result.tokens_used)

    return RewriteDropResponse(
        title=ai_headline,
        ai_priority_score=llm_result.output.ai_priority_score,
        tags=llm_result.output.tags,
        summary_bullets=llm_result.output.summary_bullets,
        tokens_used=llm_result.tokens_used,
        provider_used=llm_result.provider_used,
        og_image_url=og_image_url,
    )


async def publish_and_notify(settings: Settings) -> PublishScheduledResponse:
    store = SupabaseStore(settings)
    published_rows = await store.publish_scheduled_drops()

    if not published_rows and not await store.has_published_within_hours(3):
        published_rows = await store.auto_publish_top_drafts(limit=5)

    drop_ids = [str(row["id"]) for row in published_rows if row.get("id")]
    logger.info("Publish pass complete: published=%s drops", len(drop_ids))

    try:
        briefing = await generate_and_store_top_briefing(settings, force=bool(drop_ids))
        logger.info(
            "Top briefing synced: provider=%s audio=%s words=%s",
            briefing.provider_used,
            bool(briefing.audio_url),
            len(briefing.word_timings),
        )
    except Exception as exc:
        logger.warning("Top briefing refresh skipped: %s", exc)

    push_notified = False
    if drop_ids and settings.web_app_url:
        webhook_url = f"{settings.web_app_url.rstrip('/')}/api/push/broadcast"
        try:
            async with httpx.AsyncClient(timeout=10.0) as client:
                response = await client.post(
                    webhook_url,
                    headers={"X-ADMIN-API-KEY": settings.admin_api_key},
                    json={
                        "title": "Daily Drop is live!",
                        "body": f"{len(drop_ids)} curated AI & tech drops are ready.",
                        "url": "/",
                        "drop_ids": drop_ids,
                    },
                )
                push_notified = response.is_success
                logger.info("Push webhook status=%s url=%s", response.status_code, webhook_url)
        except httpx.HTTPError as exc:
            logger.warning("Push webhook failed: %s", exc)

    return PublishScheduledResponse(
        published_count=len(drop_ids),
        drop_ids=drop_ids,
        push_notified=push_notified,
    )
