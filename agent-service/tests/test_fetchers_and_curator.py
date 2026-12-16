from datetime import UTC, datetime

from fastapi.testclient import TestClient
import pytest

from app.config.constants import (
    AI_LAB_OFFICIAL_FEEDS,
    BREAKING_TECH_FEEDS,
    EDITORIAL_SOURCE_PRIORITY,
    GLOBAL_AI_AND_TECH_FEEDS,
    INDIAN_AI_FEEDS,
)
from app.config.settings import get_settings
from app.controllers.audio_controller import AudioController
from app.controllers.crawler_controller import CrawlerController
from app.controllers.publish_controller import PublishController
from app.main import app
from app.models.audio import TopBriefingResponse
from app.models.crawler import CandidateStory
from app.models.curation import CuratedDropOutput, LLMResult
from app.models.schedule import AutomationSettingsRecord
from app.services.article_scraper_service import ArticleScraperService
from app.services.crawlers.anthropic_crawler_service import AnthropicCrawlerService
from app.services.crawlers.arxiv_crawler_service import ArxivCrawlerService
from app.services.crawlers.gitradar_crawler_service import GitRadarCrawlerService
from app.services.crawlers.reddit_crawler_service import RedditCrawlerService
from app.services.crawlers.tech_feeds_crawler_service import TechFeedsCrawlerService
from app.services.crawlers.web_news_crawler_service import WebNewsCrawlerService
from app.services.prompt_loader_service import PromptLoaderService
from app.services.schedule_evaluator_service import ScheduleEvaluatorService
from app.utils.content_filters import is_ai_relevant, matches_tech_keywords
from app.utils.text_cleaning import has_boilerplate_summary
from app.utils.url_utils import deduplicate_candidates


class FakeGroqCuratorService:
    async def curate_story(
        self,
        story: CandidateStory,
        squad_note: str | None = None,
    ) -> LLMResult:
        return LLMResult(
            output=CuratedDropOutput(
                headline=story.title,
                ai_priority_score=88,
                tags=["AI", "TECH"],
                summary_bullets=[
                    f"{story.title} launched with measurable performance improvements.",
                    "Benchmarks report significantly lower latency and memory overhead.",
                    "Developers can adopt the update directly in production workflows.",
                ],
            ),
            tokens_used=240,
            provider_used="groq:test-stub",
        )


SAMPLE_ARXIV_RSS = """<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <title>cs.AI updates on arXiv.org</title>
    <item>
      <title>Sparse Attention at 1M Context Without KV Cache Blowup</title>
      <link>https://arxiv.org/abs/2612.01492</link>
      <description>&lt;p&gt;We introduce dynamic block-level KV eviction retaining 99.1% accuracy.&lt;/p&gt;</description>
      <author>Jane Doe</author>
    </item>
    <item>
      <title>Duplicate Entry</title>
      <link>https://arxiv.org/abs/2612.01492</link>
      <description>Should be skipped because URL matches.</description>
    </item>
  </channel>
</rss>
"""


def test_article_scraper_extracts_github_and_json_ld_images() -> None:
    from bs4 import BeautifulSoup

    scraper = ArticleScraperService()
    assert (
        scraper.infer_platform_image("https://github.com/vllm-project/vllm")
        == "https://opengraph.githubassets.com/1/vllm-project/vllm"
    )
    html_doc = """<html><head>
      <script type="application/ld+json">
        {"@type": "NewsArticle", "image": {"url": "https://cdn.example.com/hero.jpg"}}
      </script>
    </head><body><article><p>Sample story body.</p></article></body></html>"""
    soup = BeautifulSoup(html_doc, "html.parser")
    assert (
        scraper._extract_og_image(soup, "https://example.com/post")
        == "https://cdn.example.com/hero.jpg"
    )


def test_prompt_loader_reads_markdown_prompts() -> None:
    loader = PromptLoaderService()
    curation_prompt = loader.load("story_curation_prompt.md")
    briefing_prompt = loader.load("top_briefing_prompt.md")
    assert "Daily Drop" in curation_prompt
    assert "script_text" in briefing_prompt


def test_hackernews_keyword_filter() -> None:
    assert matches_tech_keywords("vLLM 0.6.0 cuts LLM inference latency by 2.7x")
    assert matches_tech_keywords("Rust 1.83 adds const mut references for systems code")
    assert not matches_tech_keywords("Best sourdough bread recipes for winter weekends")


def test_parse_arxiv_feed_deduplicates_and_strips_html() -> None:
    crawler = ArxivCrawlerService()
    papers = crawler.parse_arxiv_feed(SAMPLE_ARXIV_RSS, limit=5)
    assert len(papers) == 1
    assert papers[0].source == "arxiv"
    assert papers[0].url == "https://arxiv.org/abs/2612.01492"
    assert "<p>" not in papers[0].raw_content
    assert "99.1%" in papers[0].raw_content


def test_parse_hf_daily_papers_and_boilerplate_gate() -> None:
    payload = [
        {
            "title": "SkillVec: Composing AI Skills Without Retraining",
            "summary": "Researchers introduce SkillVec to compose six specialized capabilities in LLMs without degrading general accuracy.",
            "thumbnail": "https://cdn-thumbnails.huggingface.co/social-thumbnails/papers/2612.02295.png",
            "paper": {"id": "2612.02295", "upvotes": 42, "authors": [{"name": "Alice Smith"}]},
        }
    ]
    papers = ArxivCrawlerService().parse_hf_daily_papers(payload, limit=5)
    assert len(papers) == 1
    assert papers[0].url == "https://arxiv.org/abs/2612.02295"
    assert (
        papers[0].og_image_url
        == "https://cdn-thumbnails.huggingface.co/social-thumbnails/papers/2612.02295.png"
    )

    assert has_boilerplate_summary(
        [
            "Published on huggingface.co by Hugging Face via rss.",
            "Read the full technical write-up and discussion on huggingface.co.",
            "Open the original source for full benchmarks and implementation details.",
        ]
    )
    assert not has_boilerplate_summary(
        [
            "Alibaba released Qwen4-35B-A3B for local multimodal inference.",
            "It uses a mixture-of-experts architecture with a 1M-token context window.",
            "Developers can run it on-device using transformers or llama.cpp.",
        ]
    )


def test_parse_github_search_payload() -> None:
    payload = {
        "items": [
            {
                "full_name": "vllm-project/vllm",
                "html_url": "https://github.com/vllm-project/vllm",
                "description": "High-throughput and memory-efficient inference engine for LLMs",
                "language": "Python",
                "stargazers_count": 42000,
                "topics": ["llm", "inference", "cuda"],
                "owner": {"login": "vllm-project"},
            }
        ]
    }
    repos = GitRadarCrawlerService().parse_payload(payload, limit=5)
    assert len(repos) == 1
    assert repos[0].source == "github"
    assert "vllm-project/vllm" in repos[0].title
    assert repos[0].score_hint == 1000


def test_deduplicate_candidates_normalizes_trailing_slash() -> None:
    candidates = [
        CandidateStory(title="A", url="https://example.com/post/", source="hackernews"),
        CandidateStory(title="B", url="https://example.com/fresh", source="hackernews"),
        CandidateStory(title="C", url="https://example.com/fresh/", source="github"),
    ]
    result = deduplicate_candidates(candidates, {"https://example.com/post"})
    assert len(result) == 1
    assert result[0].url == "https://example.com/fresh"


def test_curated_drop_output_validation_normalizes_tags_and_bullets() -> None:
    output = CuratedDropOutput.model_validate(
        {
            "ai_priority_score": 91,
            "tags": ["#ai", "devtools", "systems", "extra_ignored"],
            "summary_bullets": ["Bullet 1", "Bullet 2"],
        }
    )
    assert output.tags == ["AI", "DEVTOOLS", "SYSTEMS"]
    assert len(output.summary_bullets) == 3


def test_health_openapi_and_admin_key_protection() -> None:
    client = TestClient(app)
    health = client.get("/health")
    assert health.status_code == 200
    assert health.json()["status"] == "ok"

    openapi = client.get("/openapi.json")
    assert openapi.status_code == 200
    paths = openapi.json()["paths"]
    for expected in (
        "/health",
        "/agents/fetch-live",
        "/agents/filter-drafts",
        "/agents/summarize-url",
        "/agents/rewrite-drop",
        "/drops/publish-scheduled",
        "/schedule/due",
        "/schedule/mark-ran",
        "/game/today",
        "/game/today/refresh",
        "/audio/top-briefing",
        "/audio/top-briefing/refresh",
        "/audio/synthesize",
    ):
        assert expected in paths

    unauthorized = client.post("/agents/fetch-live", json={"agent": "hackernews"})
    assert unauthorized.status_code == 401


@pytest.mark.asyncio
async def test_summarize_url_endpoint(monkeypatch: pytest.MonkeyPatch) -> None:
    async def fake_scrape(_self, _url: str, timeout: float = 12.0) -> tuple[str, str, str | None]:
        return (
            "SQLite 3.48 Native Vector Search",
            "SQLite 3.48 introduces built-in quantized vector similarity indexing. Benchmarks hit sub-5ms queries.",
            None,
        )

    monkeypatch.setattr(
        "app.services.article_scraper_service.ArticleScraperService.scrape_article",
        fake_scrape,
    )
    monkeypatch.setattr(
        "app.controllers.curation_controller.GroqCuratorService",
        lambda _settings: FakeGroqCuratorService(),
    )

    client = TestClient(app)
    api_key = get_settings().admin_api_key
    response = client.post(
        "/agents/summarize-url",
        headers={"X-ADMIN-API-KEY": api_key},
        json={
            "url": "https://sqlite.org/releaselog/3_48_0.html",
            "squad_note": "Great for local RAG",
        },
    )
    assert response.status_code == 200
    body = response.json()
    assert body["title"] == "SQLite 3.48 Native Vector Search"
    assert len(body["summary_bullets"]) == 3
    assert 0 <= body["ai_priority_score"] <= 100


def test_fetch_live_endpoint_returns_curated_drops(monkeypatch: pytest.MonkeyPatch) -> None:
    async def fake_hn_fetch(_self, limit: int = 6) -> list[CandidateStory]:
        return [
            CandidateStory(
                title="Llama 4 Inference Engine Benchmarks",
                url="https://example.com/llama-4-bench",
                source="hackernews",
                raw_content="New quantization kernels cut latency by 40 percent on single-node H100 clusters. Memory bandwidth utilization hits 88 percent.",
                score_hint=420,
                author="pg",
            )
        ]

    class DummyStorage:
        enabled = False

        async def get_existing_urls(self) -> set[str]:
            return set()

        async def get_recent_drop_titles(self, **_kwargs) -> list[str]:
            return []

        async def insert_drop(self, payload: dict) -> dict:
            return payload

        async def create_agent_run(self, _agent: str) -> str:
            return "test-run-id"

        async def update_agent_run(self, *args, **kwargs) -> None:
            return None

    class PassThroughEditorialFilter:
        async def filter_candidates(self, candidates, recent_titles=None, **_kwargs):
            from app.models.editorial import EditorialFilterSummary

            return candidates, EditorialFilterSummary(
                total_evaluated=len(candidates),
                kept_count=len(candidates),
            )

    monkeypatch.setattr(
        "app.services.crawlers.hackernews_crawler_service.HackerNewsCrawlerService.fetch",
        fake_hn_fetch,
    )
    monkeypatch.setattr(
        "app.controllers.crawler_controller.GroqCuratorService",
        lambda _settings: FakeGroqCuratorService(),
    )
    monkeypatch.setattr(
        "app.controllers.crawler_controller.EditorialFilterService",
        lambda _settings: PassThroughEditorialFilter(),
    )
    monkeypatch.setattr(
        "app.controllers.crawler_controller.SupabaseStorageService",
        lambda _settings: DummyStorage(),
    )

    client = TestClient(app)
    api_key = get_settings().admin_api_key
    response = client.post(
        "/agents/fetch-live",
        headers={"X-ADMIN-API-KEY": api_key},
        json={"agent": "hackernews", "existing_urls": []},
    )
    assert response.status_code == 200
    body = response.json()
    assert body["run"]["status"] == "success"
    assert len(body["drops"]) == 1
    assert body["drops"][0]["url"] == "https://example.com/llama-4-bench"
    assert len(body["drops"][0]["summary_bullets"]) == 3


def test_parse_reddit_posts_filters_low_signal() -> None:
    posts = [
        {
            "subreddit": "LocalLLaMA",
            "title": "[P] Fast quantized speculative decoding in pure C++",
            "url": "https://github.com/example/spec-decode",
            "permalink": "/r/LocalLLaMA/comments/abc/fast_quantized",
            "selftext": "Benchmark shows 2.4x token speed improvement on consumer GPUs.",
            "score": 320,
            "num_comments": 48,
            "author": "ml_dev",
        },
        {
            "subreddit": "ClaudeAI",
            "title": "Help! Is Claude down for anyone else?",
            "url": "https://www.reddit.com/r/ClaudeAI/comments/xyz/help",
            "score": 5,
        },
    ]
    parsed = RedditCrawlerService().parse_posts(posts, limit=5)
    assert len(parsed) == 1
    assert parsed[0].source == "reddit"
    assert "[r/LocalLLaMA]" in parsed[0].title


def test_parse_anthropic_and_tech_rss_feeds() -> None:
    sample_xml = """<?xml version="1.0" encoding="UTF-8"?>
    <rss version="2.0" xmlns:media="http://search.yahoo.com/mrss/">
      <channel>
        <item>
          <title>Migrating our Messages API to Rust</title>
          <link>https://www.anthropic.com/engineering/messages-api-rust</link>
          <description>How Anthropic lowered p99 tail latency across global inference clusters.</description>
          <media:content url="https://www.anthropic.com/images/rust-api.png" />
        </item>
      </channel>
    </rss>"""

    anthropic_items = AnthropicCrawlerService().parse_feed(sample_xml, limit=3)
    assert len(anthropic_items) == 1
    assert anthropic_items[0].source == "anthropic"

    rss_items = TechFeedsCrawlerService().parse_feed(sample_xml, publisher_name="OpenAI", limit=3)
    assert len(rss_items) == 1
    assert rss_items[0].source == "rss"
    assert rss_items[0].og_image_url == "https://www.anthropic.com/images/rust-api.png"


def test_parse_indian_ai_rss_filters_non_ai_noise() -> None:
    sample_xml = """<?xml version="1.0" encoding="UTF-8"?>
    <rss version="2.0">
      <channel>
        <item>
          <title>D2C Snack Brand Reports FY26 Revenue Growth</title>
          <link>https://inc42.com/buzz/snack-brand-fy26</link>
          <description>Consumer snack maker expands retail footprint across tier-2 cities.</description>
        </item>
        <item>
          <title>Sarvam AI Launches Open-Weights Indic LLM Under IndiaAI Mission</title>
          <link>https://inc42.com/buzz/sarvam-ai-indic-llm</link>
          <description>Bengaluru-based Sarvam AI unveiled a sovereign foundation model trained on Indian languages.</description>
        </item>
      </channel>
    </rss>"""

    items = TechFeedsCrawlerService().parse_feed(
        sample_xml,
        publisher_name="Inc42 India AI",
        limit=3,
        require_ai_match=True,
        region_hint="India AI",
    )
    assert len(items) == 1
    assert "Sarvam AI" in items[0].title
    assert "[India AI · Inc42 India AI]" in items[0].raw_content


def test_parse_web_news_results_handles_parallel() -> None:
    items = [
        {
            "title": "NSA advises transition to post-quantum cryptography",
            "url": "https://arstechnica.com/security/pq-crypto",
            "excerpts": ["New timeline requires enterprise TLS upgrades by 2028."],
            "image": "https://arstechnica.com/img/pq.jpg",
        }
    ]
    parsed = WebNewsCrawlerService(get_settings()).parse_results(
        items, provider_label="Parallel Search", limit=3
    )
    assert len(parsed) == 1
    assert parsed[0].source == "rss"
    assert parsed[0].og_image_url == "https://arstechnica.com/img/pq.jpg"
    assert "Parallel Search" in parsed[0].raw_content


@pytest.mark.asyncio
async def test_publish_controller_triggers_autopilot_when_idle() -> None:
    class IdleStorage:
        enabled = True

        async def publish_scheduled_drops(self) -> list[dict]:
            return []

        async def has_published_within_hours(self, hours: int = 3) -> bool:
            return False

        async def auto_publish_top_drafts(self, limit: int = 5) -> list[dict]:
            return [{"id": "auto-1"}, {"id": "auto-2"}]

        async def get_pending_drafts(self, limit: int = 30) -> list[dict]:
            return []

        async def get_automation_settings(self) -> dict | None:
            return None

        async def mark_automation_job_ran(self, job: str) -> str:
            return "2026-12-15T00:00:00+00:00"

        async def get_daily_game(self, edition_date: str) -> dict | None:
            return None

        async def get_recent_published_drops(self, limit: int = 5) -> list[dict]:
            return []

        async def save_daily_game(self, **_kwargs) -> dict | None:
            return None

    class DummyAudioController(AudioController):
        async def get_or_generate_top_briefing(self, *, force: bool = False) -> TopBriefingResponse:
            return TopBriefingResponse(script_text="Stub briefing", provider_used="test")

    settings = get_settings().model_copy(update={"web_app_url": ""})
    controller = PublishController(
        settings,
        storage=IdleStorage(),  # type: ignore[arg-type]
        audio_controller=DummyAudioController(settings),
    )
    result = await controller.publish_scheduled()
    assert result.published_count == 2
    assert result.drop_ids == ["auto-1", "auto-2"]


@pytest.mark.asyncio
async def test_global_tech_news_rebalance_and_arxiv_cap(monkeypatch: pytest.MonkeyPatch) -> None:
    lab_names = {name for name, _ in AI_LAB_OFFICIAL_FEEDS}
    feed_names = {name for name, _ in GLOBAL_AI_AND_TECH_FEEDS}
    india_names = {name for name, _, _ in INDIAN_AI_FEEDS}
    breaking_names = {name for name, _ in BREAKING_TECH_FEEDS}
    assert {"OpenAI", "Google AI / Gemini", "Nvidia Newsroom", "Google DeepMind"}.issubset(
        lab_names
    )
    assert {"TechCrunch", "The Verge", "CNBC Tech", "BBC Technology"}.issubset(feed_names)
    assert {"Indian Express Tech", "The Hindu Sci-Tech", "NDTV Gadgets360"}.issubset(india_names)
    assert {
        "AI Giants Breaking",
        "India Top Press Tech",
        "Global Big Tech",
        "Global Breaking Tech",
        "India Tech & AI",
    }.issubset(breaking_names)
    assert EDITORIAL_SOURCE_PRIORITY["rss"] > EDITORIAL_SOURCE_PRIORITY["arxiv"]
    assert is_ai_relevant("DeepSeek R2 cuts reasoning cost by 60%", "")
    assert is_ai_relevant("Microsoft cloud outage disrupts airlines across India", "")
    assert not is_ai_relevant("D2C snack brand opens new retail stores", "")

    captured_limits: list[int] = []

    async def fake_arxiv_fetch(_self, limit: int = 5) -> list[CandidateStory]:
        captured_limits.append(limit)
        return []

    monkeypatch.setattr(
        "app.services.crawlers.arxiv_crawler_service.ArxivCrawlerService.fetch",
        fake_arxiv_fetch,
    )
    controller = CrawlerController(get_settings())
    channel, items, err = await controller._run_channel("arxiv", limit=10)
    assert channel == "arxiv"
    assert items == []
    assert err is None
    assert captured_limits == [3]


def test_schedule_evaluator_handles_interval_and_fixed_times() -> None:
    evaluator = ScheduleEvaluatorService()
    # 03:45 UTC == 09:15 IST
    now_utc = datetime(2026, 12, 15, 3, 45, tzinfo=UTC)

    cfg = AutomationSettingsRecord(
        timezone="Asia/Kolkata",
        fetch_enabled=True,
        fetch_mode="interval",
        fetch_interval_hours=4,
        last_fetch_at="2026-12-15T01:30:00+00:00",  # 2h15m ago -> not due
        publish_enabled=True,
        publish_mode="fixed_times",
        publish_times=["09:00", "18:00"],
        last_publish_at="2026-12-14T12:35:00+00:00",  # yesterday evening -> due for 09:00 IST
    )
    res = evaluator.evaluate(cfg, now_utc=now_utc)
    assert res.fetch_due is False
    assert res.publish_due is True
    assert res.publish_reason == "due_for_slot_09:00"

    # Once marked ran for 09:00 IST slot, must not double-fire
    cfg_after = cfg.model_copy(update={"last_publish_at": "2026-12-15T03:46:00+00:00"})
    res_after = evaluator.evaluate(cfg_after, now_utc=datetime(2026, 12, 15, 4, 0, tzinfo=UTC))
    assert res_after.publish_due is False
    assert res_after.publish_reason == "already_ran_for_09:00"


@pytest.mark.asyncio
async def test_daily_game_service_fallback_builds_real_and_myth_rounds() -> None:
    from app.services.daily_game_service import DailyGameService

    settings = get_settings().model_copy(update={"groq_api_key": ""})
    service = DailyGameService(settings)
    stories = [
        {
            "id": "drop-1",
            "title": "OpenAI launches GPT-6.3 Astra with native reasoning",
            "tags": ["OPENAI"],
            "summary_bullets": ["OpenAI unveiled GPT-6.3 Astra with 2x faster reasoning."],
        },
        {
            "id": "drop-2",
            "title": "Nvidia unveils next-gen Rubin inference cluster",
            "tags": ["NVIDIA"],
            "summary_bullets": ["Nvidia announced Rubin GPUs cutting inference cost by 40%."],
        },
        {
            "id": "drop-3",
            "title": "IndiaAI Mission expands national GPU compute pool",
            "tags": ["INDIA AI"],
            "summary_bullets": ["MeitY added 10,000 subsidized GPUs for Indian AI startups."],
        },
        {
            "id": "drop-4",
            "title": "DeepSeek open-sources distilled coding model",
            "tags": ["DEEPSEEK"],
            "summary_bullets": ["DeepSeek released a compact coding model under MIT license."],
        },
    ]
    title, rounds, provider = await service.generate_daily_rounds(stories)
    assert title == "Catch the Drop"
    assert provider == "deterministic:no-key"
    assert len(rounds) == 6
    assert any(r.is_real for r in rounds)
    assert any(not r.is_real for r in rounds)
