import re

from app.models.crawler import CandidateStory


def normalize_url(url: str) -> str:
    return url.strip().rstrip("/")


def canonical_arxiv_url(raw_url: str) -> str:
    url = str(raw_url or "").strip()
    match = re.search(r"(\d{4}\.\d{4,5})(?:v\d+)?", url)
    if match and "arxiv.org" in url:
        return f"https://arxiv.org/abs/{match.group(1)}"
    return url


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


def interleave_buckets(buckets: list[list[CandidateStory]]) -> list[CandidateStory]:
    interleaved: list[CandidateStory] = []
    seen_urls: set[str] = set()
    max_len = max((len(b) for b in buckets), default=0)
    for idx in range(max_len):
        for bucket in buckets:
            if idx < len(bucket):
                story = bucket[idx]
                key = normalize_url(story.url)
                if key not in seen_urls:
                    seen_urls.add(key)
                    interleaved.append(story)
    return interleaved
