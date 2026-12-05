import html
import json
import re

from app.config.constants import BOILERPLATE_SUMMARY_PHRASES

_LABEL_PREFIX_RE = re.compile(
    r"^(?:what\s+happened|the\s+news|results?|key\s+results?|impact|why\s+it\s+matters)\s*[:\-—]\s*",
    flags=re.IGNORECASE,
)

_TRAILING_PUBLISHER_RE = re.compile(
    r"\s+-\s+(?:Reuters|Bloomberg|The Verge|TechCrunch|Wired|Ars Technica)$",
    flags=re.IGNORECASE,
)


def strip_html(text: str) -> str:
    unescaped = html.unescape(text or "")
    cleaned = re.sub(r"<[^>]+>", " ", unescaped)
    cleaned = re.sub(r"\[(?:…|\.\.\.|&#\d+;)\]", "", cleaned)
    return re.sub(r"\s+", " ", cleaned).strip()


def strip_arxiv_prefix(text: str) -> str:
    cleaned = strip_html(text)
    cleaned = re.sub(
        r"^arXiv:\S+\s+Announce Type:\s+\S+\s+Abstract:\s*",
        "",
        cleaned,
        flags=re.IGNORECASE,
    )
    return re.sub(r"\s+", " ", cleaned).strip()


def clean_bullet_text(text: str) -> str:
    cleaned = html.unescape(str(text or "")).strip()
    cleaned = re.sub(r"\[(?:…|\.\.\.|&#\d+;)\]", "", cleaned)
    cleaned = _LABEL_PREFIX_RE.sub("", cleaned).strip()
    cleaned = re.sub(r"\s+", " ", cleaned)
    if cleaned and cleaned[-1] not in ".!?":
        cleaned += "."
    return cleaned


def clean_headline_text(headline: str, fallback_title: str) -> str:
    candidate = html.unescape(str(headline or "")).strip().strip('"').strip("'")
    if len(candidate) < 12:
        candidate = html.unescape(str(fallback_title or "")).strip()
    candidate = re.sub(r"^(?:\[[^\]]+\]\s*)+", "", candidate)
    candidate = _TRAILING_PUBLISHER_RE.sub("", candidate)
    candidate = re.sub(r"\s+", " ", candidate).strip()
    if len(candidate) > 110:
        candidate = candidate[:107].rsplit(" ", 1)[0].rstrip(",;:-")
    return candidate


def clean_spoken_text(text: str) -> str:
    cleaned = re.sub(r"[*_`#]+", "", str(text or "")).strip()
    return re.sub(r"\s+", " ", cleaned)


def extract_json_object(raw_text: str) -> dict:
    cleaned = raw_text.strip()
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*|\s*```$", "", cleaned, flags=re.DOTALL)
    start, end = cleaned.find("{"), cleaned.rfind("}")
    if start != -1 and end > start:
        cleaned = cleaned[start : end + 1]
    return json.loads(cleaned)


def has_boilerplate_summary(bullets: list[str]) -> bool:
    cleaned = [re.sub(r"\s+", " ", str(b or "")).strip() for b in bullets if str(b or "").strip()]
    if len(cleaned) < 2 or len({b.lower() for b in cleaned}) < 2:
        return True
    joined = " ".join(cleaned)
    if len(joined) < 75:
        return True
    lower_joined = joined.lower()
    return any(phrase in lower_joined for phrase in BOILERPLATE_SUMMARY_PHRASES)
