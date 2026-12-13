import re

from app.utils.text_cleaning import has_boilerplate_summary

_RAW_URL_RE = re.compile(r"https?://\S+", flags=re.IGNORECASE)
_HTML_TAG_RE = re.compile(r"<[a-z/][^>]*>", flags=re.IGNORECASE)
_HTML_ENTITY_RE = re.compile(r"&(?:#\d+|#x[0-9a-f]+|[a-z]{2,8});", flags=re.IGNORECASE)
_TRUNCATED_ENDING_RE = re.compile(r"(?:\.\.\.|…)$")
_EXCESSIVE_SYMBOLS_RE = re.compile(r"[{}\[\]|\\<>]{2,}|[_]{2,}")
_ALL_CAPS_WORD_RE = re.compile(r"\b[A-Z]{5,}\b")


def validate_human_readability(
    headline: str,
    summary_bullets: list[str],
) -> tuple[bool, str | None]:
    """Validates that a curated headline and 3-bullet summary are clear and readable to humans."""
    clean_headline = (headline or "").strip()
    if len(clean_headline) < 16 or len(clean_headline) > 130:
        return False, "Headline length is outside readable bounds"

    if _TRUNCATED_ENDING_RE.search(clean_headline):
        return False, "Headline is truncated with ellipsis"

    if _RAW_URL_RE.search(clean_headline) or _HTML_TAG_RE.search(clean_headline):
        return False, "Headline contains raw URL or HTML markup"

    if _HTML_ENTITY_RE.search(clean_headline):
        return False, "Headline contains unescaped HTML entities"

    if _EXCESSIVE_SYMBOLS_RE.search(clean_headline):
        return False, "Headline contains unreadable code or markup symbols"

    # Reject shouting ALL-CAPS headlines (allow normal acronyms like NVIDIA/OPENAI/INDIA).
    caps_words = _ALL_CAPS_WORD_RE.findall(clean_headline)
    total_words = max(1, len(clean_headline.split()))
    if len(caps_words) >= 4 and len(caps_words) / total_words > 0.45:
        return False, "Headline uses excessive ALL-CAPS shouting"

    if len(summary_bullets) < 2:
        return False, "Summary has fewer than 2 readable sentences"

    if has_boilerplate_summary(summary_bullets):
        return False, "Summary contains low-quality boilerplate filler"

    for bullet in summary_bullets:
        text = (bullet or "").strip()
        if len(text) < 24:
            return False, "Summary contains an incomplete or overly short sentence"
        if _RAW_URL_RE.search(text) or _HTML_TAG_RE.search(text) or _HTML_ENTITY_RE.search(text):
            return False, "Summary contains raw URLs or HTML artifacts"
        if _TRUNCATED_ENDING_RE.search(text):
            return False, "Summary contains truncated ellipsis text"
        if _EXCESSIVE_SYMBOLS_RE.search(text):
            return False, "Summary contains raw syntax or garbled characters"

    # Reject repetitive bullets that say nearly the same sentence twice.
    normalized_bullets = [re.sub(r"[^a-z0-9]+", " ", b.lower()).strip() for b in summary_bullets]
    if len(set(normalized_bullets)) < len(normalized_bullets):
        return False, "Summary repeats the same sentence"

    return True, None
