import re

from app.config.constants import (
    EDITORIAL_TITLE_SIMILARITY_THRESHOLD,
    MIXED_INFO_TITLE_PATTERNS,
    UNNECESSARY_TITLE_PATTERNS,
)

_STOPWORDS: frozenset[str] = frozenset(
    {
        "a",
        "an",
        "the",
        "and",
        "or",
        "for",
        "to",
        "of",
        "in",
        "on",
        "at",
        "by",
        "with",
        "from",
        "is",
        "are",
        "was",
        "were",
        "be",
        "as",
        "it",
        "its",
        "this",
        "that",
        "new",
        "now",
        "how",
        "why",
        "what",
        "over",
        "into",
        "about",
        "after",
        "amid",
        "says",
        "say",
        "report",
        "news",
        "today",
    }
)

_NON_WORD_RE = re.compile(r"[^a-z0-9]+")
_LISTICLE_RE = re.compile(
    r"(?:\b(?:top|best)\s+\d+\s+(?:ai|tech|llm|machine learning|developer|coding|startup|news|stories|tools|models|updates|breakthroughs|things|ways|reasons)\b"
    r"|\b\d+\s+(?:best|top|biggest|major|must[- ]know|key)\s+(?:ai|tech|stories|news|tools|updates|things|ways|reasons)\b"
    r"|\b(?:these|here)\s+are\s+(?:the\s+)?(?:top|best)\s+\d+\b)",
    flags=re.IGNORECASE,
)
_BODY_LISTICLE_RE = re.compile(
    r"\b(?:these|here)\s+are\s+(?:the\s+)?(?:top|best)\s+\d+\s+(?:ai|tech|news|stories|tools)\b",
    flags=re.IGNORECASE,
)
_PUBLISHER_SUFFIX_RE = re.compile(r"\s+[-|–—]\s+[^-|–—]{2,40}$")
_BRACKET_PREFIX_RE = re.compile(r"^(?:\[[^\]]+\]\s*)+")


def tokenize_story_title(title: str) -> set[str]:
    """Extracts meaningful lowercase content tokens from a story headline."""
    cleaned = _BRACKET_PREFIX_RE.sub("", (title or "").strip())
    cleaned = _PUBLISHER_SUFFIX_RE.sub("", cleaned)
    raw_tokens = _NON_WORD_RE.sub(" ", cleaned.lower()).split()
    return {tok for tok in raw_tokens if len(tok) > 1 and tok not in _STOPWORDS}


def title_similarity(title_a: str, title_b: str) -> float:
    """Computes overlap/Jaccard similarity between two headlines to catch repetitive stories."""
    tokens_a = tokenize_story_title(title_a)
    tokens_b = tokenize_story_title(title_b)
    if not tokens_a or not tokens_b:
        return 0.0

    intersection = len(tokens_a & tokens_b)
    if intersection == 0:
        return 0.0

    union = len(tokens_a | tokens_b)
    jaccard = intersection / union
    overlap = intersection / min(len(tokens_a), len(tokens_b))
    # Weighted blend catches both exact rewrites and shorter/longer variants of the same event.
    return max(jaccard, overlap * 0.82 if intersection >= 3 else jaccard)


def is_similar_headline(
    title_a: str,
    title_b: str,
    threshold: float = EDITORIAL_TITLE_SIMILARITY_THRESHOLD,
) -> bool:
    return title_similarity(title_a, title_b) >= threshold


def detect_deterministic_rejection(title: str, content: str = "") -> tuple[str, str] | None:
    """Fast rule-based gate for obvious mixed-info roundups and unnecessary promos."""
    normalized_title = (title or "").strip().lower()
    if not normalized_title:
        return ("unnecessary", "Empty headline")

    if _LISTICLE_RE.search(normalized_title):
        return ("mixed_info", "Listicle / 'Top N' roundup headline")

    if content and _BODY_LISTICLE_RE.search(content[:400]):
        return ("mixed_info", "Body opens with a 'Top N' multi-story roundup")

    for pattern in MIXED_INFO_TITLE_PATTERNS:
        if pattern in normalized_title:
            return ("mixed_info", f"Multi-story roundup/digest pattern ('{pattern.strip()}')")

    for pattern in UNNECESSARY_TITLE_PATTERNS:
        if pattern in normalized_title:
            return ("unnecessary", f"Promotional or low-signal pattern ('{pattern.strip()}')")

    # Catch multi-story bullet dumps with 4+ distinct external URLs inside a short snippet.
    if content and len(re.findall(r"https?://\S+", content[:1500])) >= 4:
        return ("mixed_info", "Article snippet mixes multiple unrelated external links")

    return None
