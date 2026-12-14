import re

from app.config.constants import HN_TECH_KEYWORDS, INDIA_AI_MATCH_KEYWORDS

_HN_KEYWORD_RE = re.compile(
    r"\b(?:" + "|".join(re.escape(kw) for kw in HN_TECH_KEYWORDS) + r")\b",
    flags=re.IGNORECASE,
)

_AI_RELEVANCE_RE = re.compile(
    r"\b(ai|artificial intelligence|llm|genai|generative ai|openai|chatgpt|gpt|anthropic|claude|"
    r"gemini|deepmind|deepseek|nvidia|gpu|chip|chips|semiconductor|indiaai|sarvam|krutrim|bharatgen|"
    r"machine learning|neural|agentic|ai agent|foundation model|deep tech|data center|"
    r"mistral|llama|hugging face|meity|iit|cybersecurity|ransomware|quantum|robotics|"
    r"microsoft|apple|google|meta|amazon|aws|cloud|outage|spacex|starlink)\b",
    flags=re.IGNORECASE,
)

_REDDIT_LOW_SIGNAL_RE = re.compile(
    r"^(?:help|question|eli5|newbie|beginner|anyone else|is .* down|my farewell|rant)",
    flags=re.IGNORECASE,
)


def matches_tech_keywords(title: str) -> bool:
    return bool(_HN_KEYWORD_RE.search(title or ""))


def is_ai_relevant(title: str, summary: str) -> bool:
    return bool(_AI_RELEVANCE_RE.search(f"{title} {summary[:400]}"))


def is_low_signal_reddit_title(title: str) -> bool:
    return len(title) < 18 or bool(_REDDIT_LOW_SIGNAL_RE.search(title))


def is_india_ai_story(row: dict) -> bool:
    haystack = " ".join(
        [
            str(row.get("title", "")),
            str(row.get("url", "")),
            " ".join(str(t) for t in (row.get("tags") or [])),
        ]
    ).lower()
    return any(keyword in haystack for keyword in INDIA_AI_MATCH_KEYWORDS)
