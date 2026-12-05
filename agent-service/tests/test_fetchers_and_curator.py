from fastapi.testclient import TestClient
import pytest

from app.config import get_settings
from app.fetchers.anthropic import parse_anthropic_feed
from app.fetchers.arxiv import parse_arxiv_feed, parse_hf_daily_papers
from app.fetchers.gitradar import parse_github_search_payload
from app.fetchers.hackernews import matches_tech_keywords
from app.fetchers.reddit import parse_reddit_posts
from app.fetchers.tech_feeds import parse_tech_rss_feed
from app.fetchers.web_news import parse_web_news_results
from app.main import app
from app.models.schemas import CandidateStory, CuratedDropOutput, LLMResult
from app.pipeline.curator import deduplicate_candidates
from app.providers.llm_provider import has_boilerplate_summary


class FakeGroqCurator:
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


def test_hackernews_keyword_filter() -> None:
    assert matches_tech_keywords("vLLM 0.6.0 cuts LLM inference latency by 2.7x")
    assert matches_tech_keywords("Rust 1.83 adds const mut references for systems code")
    assert not matches_tech_keywords("Best sourdough bread recipes for winter weekends")


def test_parse_arxiv_feed_deduplicates_and_strips_html() -> None:
    papers = parse_arxiv_feed(SAMPLE_ARXIV_RSS, limit=5)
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
    papers = parse_hf_daily_papers(payload, limit=5)
    assert len(papers) == 1
    assert papers[0].url == "https://arxiv.org/abs/2612.02295"
    assert papers[0].og_image_url == "https://cdn-thumbnails.huggingface.co/social-thumbnails/papers/2612.02295.png"

    assert has_boilerplate_summary([
        "Published on huggingface.co by Hugging Face via rss.",
        "Read the full technical write-up and discussion on huggingface.co.",
        "Open the original source for full benchmarks and implementation details.",
    ])
    assert not has_boilerplate_summary([
        "Alibaba released Qwen4-35B-A3B for local multimodal inference.",
        "It uses a mixture-of-experts architecture with a 1M-token context window.",
        "Developers can run it on-device using transformers or llama.cpp.",
    ])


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
    repos = parse_github_search_payload(payload, limit=5)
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
    existing = {"https://example.com/post"}
    result = deduplicate_candidates(candidates, existing)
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


def test_health_and_admin_key_protection() -> None:
    client = TestClient(app)
    health = client.get("/health")
    assert health.status_code == 200
    assert health.json()["status"] == "ok"

    unauthorized = client.post("/agents/fetch-live", json={"agent": "hackernews"})
    assert unauthorized.status_code == 401


@pytest.mark.asyncio
async def test_summarize_url_endpoint(monkeypatch: pytest.MonkeyPatch) -> None:
    async def fake_scrape(_url: str) -> tuple[str, str, str | None]:
        return (
            "SQLite 3.48 Native Vector Search",
            "SQLite 3.48 introduces built-in quantized vector similarity indexing. Benchmarks hit sub-5ms queries.",
            None,
        )

    monkeypatch.setattr("app.pipeline.curator.scrape_article_context", fake_scrape)
    monkeypatch.setattr(
        "app.pipeline.curator.create_llm_provider",
        lambda _settings: FakeGroqCurator(),
    )

    client = TestClient(app)
    api_key = get_settings().admin_api_key
    response = client.post(
        "/agents/summarize-url",
        headers={"X-ADMIN-API-KEY": api_key},
        json={"url": "https://sqlite.org/releaselog/3_48_0.html", "squad_note": "Great for local RAG"},
    )
    assert response.status_code == 200
    body = response.json()
    assert body["title"] == "SQLite 3.48 Native Vector Search"
    assert len(body["summary_bullets"]) == 3
    assert 0 <= body["ai_priority_score"] <= 100


def test_fetch_live_endpoint_returns_curated_drops(monkeypatch: pytest.MonkeyPatch) -> None:
    async def fake_hn(limit: int = 6) -> list[CandidateStory]:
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

    monkeypatch.setattr("app.pipeline.curator.fetch_hackernews_stories", fake_hn)
    monkeypatch.setattr(
        "app.pipeline.curator.create_llm_provider",
        lambda _settings: FakeGroqCurator(),
    )

    class DummyStore:
        enabled = False

        async def get_existing_urls(self) -> set[str]:
            return set()

        async def insert_drop(self, payload: dict) -> dict:
            return payload

        async def create_agent_run(self, _agent: str) -> str:
            return "test-run-id"

        async def update_agent_run(self, *args, **kwargs) -> None:
            return None

    monkeypatch.setattr("app.pipeline.curator.SupabaseStore", lambda _s: DummyStore())
    monkeypatch.setattr("app.main.SupabaseStore", lambda _s: DummyStore())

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
    parsed = parse_reddit_posts(posts, limit=5)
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

    anthropic_items = parse_anthropic_feed(sample_xml, limit=3)
    assert len(anthropic_items) == 1
    assert anthropic_items[0].source == "anthropic"

    rss_items = parse_tech_rss_feed(sample_xml, publisher_name="OpenAI", limit=3)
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

    items = parse_tech_rss_feed(
        sample_xml,
        publisher_name="Inc42 India AI",
        limit=3,
        require_ai_match=True,
        region_hint="India AI",
    )
    assert len(items) == 1
    assert "Sarvam AI" in items[0].title
    assert "[India AI · Inc42 India AI]" in items[0].raw_content


def test_parse_web_news_results_handles_parallel_and_currents() -> None:
    items = [
        {
            "title": "NSA advises transition to post-quantum cryptography",
            "url": "https://arstechnica.com/security/pq-crypto",
            "excerpts": ["New timeline requires enterprise TLS upgrades by 2028."],
            "image": "https://arstechnica.com/img/pq.jpg",
        }
    ]
    parsed = parse_web_news_results(items, provider_label="Parallel Search", limit=3)
    assert len(parsed) == 1
    assert parsed[0].source == "rss"
    assert parsed[0].og_image_url == "https://arstechnica.com/img/pq.jpg"
    assert "Parallel Search" in parsed[0].raw_content


@pytest.mark.asyncio
async def test_publish_and_notify_triggers_24h_autopilot_when_idle(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    from app.pipeline import curator as curator_module

    class IdleStore:
        def __init__(self, _settings) -> None:
            self.enabled = True

        async def publish_scheduled_drops(self) -> list[dict]:
            return []

        async def has_published_within_hours(self, hours: int = 23) -> bool:
            return False

        async def auto_publish_top_drafts(self, limit: int = 5) -> list[dict]:
            return [{"id": "auto-1"}, {"id": "auto-2"}]

    monkeypatch.setattr(curator_module, "SupabaseStore", IdleStore)
    settings = get_settings().model_copy(update={"web_app_url": ""})
    result = await curator_module.publish_and_notify(settings)
    assert result.published_count == 2
    assert result.drop_ids == ["auto-1", "auto-2"]

