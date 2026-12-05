import asyncio
from datetime import datetime, timezone
from urllib.parse import urlparse
import uuid

from bs4 import BeautifulSoup
import httpx

from app.config import Settings
from app.fetchers.anthropic import fetch_anthropic_news
from app.fetchers.arxiv import fetch_arxiv_papers
from app.fetchers.gitradar import fetch_gitradar_repos
from app.fetchers.hackernews import fetch_hackernews_stories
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
from app.providers.llm_provider import (
    create_llm_provider,
    has_boilerplate_summary,
)
from app.services.anchor_narrator import generate_and_store_top_briefing
from app.services.supabase_client import SupabaseStore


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


async def scrape_url_text(url: str) -> tuple[str, str, str | None]:
    """Fetch readable title, body text, and og:image from a submitted web page."""
    fallback_title = urlparse(url).netloc or url
    headers = {"User-Agent": "DailyDropBot/1.0 (+https://dailydrop.dev)"}
    try:
        async with httpx.AsyncClient(timeout=12.0, follow_redirects=True) as client:
            response = await client.get(url, headers=headers)
            response.raise_for_status()
            html = response.text
    except httpx.HTTPError:
        return fallback_title, "", None

    soup = BeautifulSoup(html, "html.parser")
    for tag in soup(["script", "style", "nav", "footer", "noscript", "svg"]):
        tag.decompose()

    og_title = soup.find("meta", attrs={"property": "og:title"})
    og_image = soup.find("meta", attrs={"property": "og:image"})
    image_url = str(og_image.get("content")).strip() if og_image and og_image.get("content") else None

    title = (
        (og_title.get("content") if og_title else None)
        or (soup.title.string if soup.title and soup.title.string else None)
        or fallback_title
    )
    title = str(title).strip()[:180]

    meta_desc = soup.find("meta", attrs={"name": "description"}) or soup.find(
        "meta", attrs={"property": "og:description"}
    )
    abstract_block = soup.find("blockquote", class_="abstract")
    readme_article = soup.find("article", class_="markdown-body")
    scope = readme_article or soup
    paragraphs = [p.get_text(" ", strip=True) for p in scope.find_all("p")]
    filtered_paragraphs = [
        p
        for p in paragraphs
        if len(p) > 40 and "arxivlabs" not in p.lower()
    ][:12]

    parts = []
    if abstract_block:
        parts.append(abstract_block.get_text(" ", strip=True).replace("Abstract:", "").strip())
    if meta_desc and meta_desc.get("content"):
        parts.append(str(meta_desc.get("content")).strip())
    parts.extend(filtered_paragraphs)
    return title, "\n".join(parts)[:3500], image_url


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
            return (
                agent_name,
                await fetch_reddit_stories(
                    limit=limit,
                    reddit_client_id=settings.reddit_client_id,
                    reddit_client_secret=settings.reddit_client_secret,
                ),
                None,
            )
        if agent_name == "anthropic":
            return agent_name, await fetch_anthropic_news(limit=limit), None
        if agent_name == "tech_feeds":
            return agent_name, await fetch_tech_feed_stories(limit=max(limit, 8)), None
        if agent_name == "web_news":
            return agent_name, await fetch_web_news_stories(settings=settings, limit=max(limit, 6)), None
        return agent_name, [], f"Unknown agent '{agent_name}'"
    except Exception as exc:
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

    targets: list[str] = (
        ["anthropic", "reddit", "tech_feeds", "web_news", "hackernews", "gitradar", "arxiv"]
        if agent_name == "all"
        else [agent_name]
    )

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
        agent_started = started_at
        agent_logs: list[AgentLogEntry] = []
        agent_tokens = 0

        if error:
            msg = f"Agent '{target}' encountered error: {error}"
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
                    started_at=agent_started,
                    finished_at=datetime.now(timezone.utc).isoformat(),
                )
            )
            continue

        total_fetched += len(stories)
        fresh = deduplicate_candidates(stories, known_urls)
        for item in fresh:
            known_urls.add(normalize_url(item.url))

        fetch_msg = (
            f"Agent '{target}' crawled {len(stories)} live items "
            f"({len(fresh)} new after dedup)."
        )
        agent_logs.append(_make_log(fetch_msg, level="info"))
        combined_logs.append(_make_log(fetch_msg, level="info"))

        sem = asyncio.Semaphore(2)

        async def process_story(story: CandidateStory) -> tuple[CuratedDropRecord | None, int, str | None]:
            async with sem:
                try:
                    enriched_story = story
                    if len(story.raw_content.strip()) < 220 and story.url.startswith("http"):
                        _, scraped_text, scraped_img = await scrape_url_text(story.url)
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
                        return (
                            None,
                            0,
                            f"Skipped '{story.title[:48]}': insufficient article body",
                        )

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

        done_msg = (
            f"Agent '{target}' curated {saved_for_agent} stories "
            f"({agent_tokens} tokens)."
        )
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
                started_at=agent_started,
                finished_at=datetime.now(timezone.utc).isoformat(),
            )
        )

    curated_drops.sort(key=lambda d: d.ai_priority_score, reverse=True)
    finished_at = datetime.now(timezone.utc).isoformat()
    overall_status = (
        "success"
        if any(r.status == "success" for r in per_agent_runs)
        else "failed"
    )

    if store.enabled:
        await store.update_agent_run(
            effective_run_id,
            status=overall_status,
            stories_fetched=total_fetched,
            tokens_used=total_tokens,
            logs=combined_logs,
            finished=True,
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

    return LiveFetchResponse(
        run=overall_run,
        agent_runs=per_agent_runs,
        drops=curated_drops,
    )


async def curate_agent_run(
    agent_name: AgentName,
    settings: Settings,
    run_id: str,
) -> dict:
    result = await fetch_and_curate_live(
        agent_name=agent_name,
        settings=settings,
        run_id=run_id,
    )
    return result.model_dump()


async def summarize_friend_url(
    request: SummarizeUrlRequest,
    settings: Settings,
) -> SummarizeUrlResponse:
    scraped_title, readable_text, og_image_url = await scrape_url_text(request.url)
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
    scraped_title, readable_text, og_image_url = await scrape_url_text(request.url)
    context_parts = [
        readable_text.strip(),
        "\n".join(request.existing_bullets).strip(),
    ]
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

    # Hands-free Auto-Pilot: if nothing was manually scheduled or published in the last 3h,
    # automatically promote the top 5 freshest AI-crawled drafts so users always get fresh news.
    if not published_rows and not await store.has_published_within_hours(3):
        published_rows = await store.auto_publish_top_drafts(limit=5)

    drop_ids = [str(row["id"]) for row in published_rows if row.get("id")]

    # Pre-generate & persist the unified Top 5 AI audio briefing right after publishing
    try:
        await generate_and_store_top_briefing(settings, force=bool(drop_ids))
    except Exception:
        pass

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
        except httpx.HTTPError:
            push_notified = False

    return PublishScheduledResponse(
        published_count=len(drop_ids),
        drop_ids=drop_ids,
        push_notified=push_notified,
    )
