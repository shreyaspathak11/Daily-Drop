from fastapi.testclient import TestClient
import pytest

from app.config.settings import get_settings
from app.main import app
from app.models.crawler import CandidateStory
from app.models.editorial import EditorialDecision
from app.services.editorial_filter_service import EditorialFilterService
from app.services.prompt_loader_service import PromptLoaderService
from app.utils.readability_validator import validate_human_readability
from app.utils.story_similarity import (
    detect_deterministic_rejection,
    is_similar_headline,
)


def test_human_readability_validator_catches_garbled_and_keeps_clear_stories() -> None:
    ok, reason = validate_human_readability(
        "Anthropic Launches Claude 4.5 With Faster Coding Performance",
        [
            "Anthropic released Claude 4.5 today with improved tool calling for engineers.",
            "Internal benchmarks show a 22 percent jump on real-world software bug fixes.",
            "Developers can access the model immediately via API and Claude Code.",
        ],
    )
    assert ok is True
    assert reason is None

    bad_ellipsis, _ = validate_human_readability(
        "OpenAI unveils new model that...",
        ["Sentence one is long enough to read.", "Sentence two is also clear and complete."],
    )
    assert bad_ellipsis is False

    bad_html, _ = validate_human_readability(
        "Google releases Gemini update for developers",
        [
            "Visit https://example.com/raw-link for more details right now.",
            "Second sentence has <b>raw html</b> inside the summary text.",
        ],
    )
    assert bad_html is False

    bad_repeat, _ = validate_human_readability(
        "Nvidia launches new Blackwell Ultra chip",
        [
            "Nvidia launched Blackwell Ultra for inference workloads today.",
            "Nvidia launched Blackwell Ultra for inference workloads today.",
        ],
    )
    assert bad_repeat is False


def test_editorial_prompt_exists() -> None:
    prompt = PromptLoaderService().load("editorial_filter_prompt.md")
    assert "duplicate" in prompt
    assert "unnecessary" in prompt
    assert "mixed_info" in prompt


def test_deterministic_editorial_rules_catch_roundups_and_promos() -> None:
    assert detect_deterministic_rejection("Weekly Roundup: Everything in AI") is not None
    assert detect_deterministic_rejection("Top 10 AI coding assistants to try in 2026") is not None
    assert (
        detect_deterministic_rejection("These are the top 10 AI news stories this week") is not None
    )
    assert (
        detect_deterministic_rejection(
            "AI recap for builders",
            "Here are the top 10 AI news highlights you missed today.",
        )
        is not None
    )
    assert detect_deterministic_rejection("Register Now: Free Enterprise AI Webinar") is not None
    assert (
        detect_deterministic_rejection(
            "Random Link Dump",
            "Check https://a.com https://b.com https://c.com https://d.com for more",
        )
        is not None
    )
    assert (
        detect_deterministic_rejection(
            "Anthropic releases Claude 4.5 with 2x faster tool use",
            "Anthropic announced Claude 4.5 today with improved coding benchmarks.",
        )
        is None
    )


def test_headline_similarity_catches_repetitive_coverage() -> None:
    assert is_similar_headline(
        "OpenAI launches GPT-5 with native reasoning",
        "OpenAI launches GPT-5 with native reasoning — TechCrunch",
    )
    assert is_similar_headline(
        "[r/LocalLLaMA] DeepSeek releases open-weights R2 reasoning model",
        "DeepSeek releases open-weights R2 reasoning model today",
    )
    assert not is_similar_headline(
        "Anthropic launches Claude Code desktop app",
        "Nvidia unveils Blackwell Ultra rack architecture",
    )


@pytest.mark.asyncio
async def test_editorial_filter_keeps_primary_source_and_drops_duplicates_and_mixed_info(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    service = EditorialFilterService(get_settings())

    async def fake_llm_eval(_candidates, _recent):
        return (
            {
                "c4": EditorialDecision(
                    id="c4",
                    keep=False,
                    rejection_type="unnecessary",
                    reason="Vague hype opinion piece without concrete launch facts.",
                ),
                "c5": EditorialDecision(
                    id="c5",
                    keep=False,
                    rejection_type="mixed_info",
                    reason="Mixes three unrelated company rumors in one snippet.",
                ),
            },
            310,
        )

    monkeypatch.setattr(service, "_evaluate_with_llm", fake_llm_eval)

    candidates = [
        CandidateStory(
            title="Anthropic launches Claude 4.5 for software engineering",
            url="https://reddit.com/r/ClaudeAI/post1",
            source="reddit",
            raw_content="Reddit users discussing the Claude 4.5 launch.",
            score_hint=250,
        ),
        CandidateStory(
            title="Anthropic launches Claude 4.5 for software engineering",
            url="https://www.anthropic.com/news/claude-4-5",
            source="anthropic",
            raw_content="Official launch announcement with SWE-bench benchmarks.",
            score_hint=100,
        ),
        CandidateStory(
            title="Weekly Roundup: AI tools and links you missed",
            url="https://blog.example.com/roundup",
            source="rss",
            raw_content="A bundle of 15 unrelated AI stories.",
        ),
        CandidateStory(
            title="Why AI might change everything someday",
            url="https://opinion.example.com/hype",
            source="rss",
            raw_content="Generic opinion piece with no concrete release.",
        ),
        CandidateStory(
            title="Rumors swirl about GPU delays, browser updates, and startup exits",
            url="https://mixed.example.com/rumors",
            source="rss",
            raw_content="Unrelated rumors mashed together.",
        ),
        CandidateStory(
            title="Sarvam AI unveils Indic voice model under IndiaAI Mission",
            url="https://analyticsindiamag.com/sarvam-voice",
            source="rss",
            raw_content="Bengaluru startup releases low-latency multilingual speech model.",
            score_hint=90,
        ),
    ]

    kept, summary = await service.filter_candidates(
        candidates,
        recent_titles=["Nvidia unveils Rubin GPU roadmap"],
        candidate_ids=["c1", "c2", "c3", "c4", "c5", "c6"],
    )

    assert len(kept) == 2
    assert kept[0].source == "anthropic"
    assert kept[1].url == "https://analyticsindiamag.com/sarvam-voice"
    assert summary.duplicate_count == 1
    assert summary.mixed_info_count == 2
    assert summary.unnecessary_count == 1
    assert summary.rejected_count == 4
    assert summary.tokens_used == 310


def test_filter_drafts_endpoint_rejects_bad_drafts(monkeypatch: pytest.MonkeyPatch) -> None:
    rejected_recorded: list[str] = []

    class FakeStorage:
        enabled = True

        async def get_pending_drafts(self, limit: int = 30) -> list[dict]:
            return [
                {
                    "id": "draft-keep",
                    "title": "vLLM 0.8 cuts multi-GPU inference latency by 40%",
                    "url": "https://github.com/vllm-project/vllm/releases/0.8",
                    "source": "github",
                    "summary_bullets": ["vLLM 0.8 shipped new speculative decoding kernels."],
                    "ai_priority_score": 92,
                },
                {
                    "id": "draft-dup",
                    "title": "OpenAI releases GPT-5 with native reasoning",
                    "url": "https://techcrunch.com/gpt-5",
                    "source": "rss",
                    "summary_bullets": ["Duplicate coverage of GPT-5 launch."],
                    "ai_priority_score": 80,
                },
                {
                    "id": "draft-mixed",
                    "title": "Top 10 AI tools and Weekly Roundup",
                    "url": "https://example.com/top-10",
                    "source": "rss",
                    "summary_bullets": ["Mixed listicle of unrelated apps."],
                    "ai_priority_score": 60,
                },
            ]

        async def get_recent_drop_titles(self, **_kwargs) -> list[str]:
            return ["OpenAI releases GPT-5 with native reasoning"]

        async def reject_drops(self, drop_ids: list[str]) -> int:
            rejected_recorded.extend(drop_ids)
            return len(drop_ids)

    async def no_op_llm(_self, _candidates, _recent):
        return {}, 0

    monkeypatch.setattr(
        "app.controllers.editorial_controller.SupabaseStorageService",
        lambda _settings: FakeStorage(),
    )
    monkeypatch.setattr(
        "app.services.editorial_filter_service.EditorialFilterService._evaluate_with_llm",
        no_op_llm,
    )

    client = TestClient(app)
    api_key = get_settings().admin_api_key
    response = client.post(
        "/agents/filter-drafts",
        headers={"X-ADMIN-API-KEY": api_key},
        json={"limit": 20, "dry_run": False},
    )

    assert response.status_code == 200
    body = response.json()
    assert body["summary"]["kept_count"] == 1
    assert body["summary"]["duplicate_count"] == 1
    assert body["summary"]["mixed_info_count"] == 1
    assert set(body["rejected_drop_ids"]) == {"draft-dup", "draft-mixed"}
    assert set(rejected_recorded) == {"draft-dup", "draft-mixed"}
