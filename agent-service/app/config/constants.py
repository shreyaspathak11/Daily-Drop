"""Centralized URLs, feed registries, model defaults, and domain constants for Daily Drop."""

# HTTP Identity
BOT_USER_AGENT = "DailyDropBot/1.0 (+https://dailydrop.dev)"
NEWS_BOT_USER_AGENT = "DailyDropNewsBot/1.0 (+https://dailydrop.dev)"
GITRADAR_USER_AGENT = "DailyDrop-GitRadar/1.0"
ARXIV_USER_AGENT = "DailyDrop-ArXivReader/1.0"

# External API Endpoints
GROQ_CHAT_COMPLETIONS_URL = "https://api.groq.com/openai/v1/chat/completions"
GITHUB_SEARCH_REPOS_URL = "https://api.github.com/search/repositories"
HACKERNEWS_API_BASE_URL = "https://hacker-news.firebaseio.com/v0"
HF_DAILY_PAPERS_API_URL = "https://huggingface.co/api/daily_papers"
PULLPUSH_REDDIT_API_URL = "https://api.pullpush.io/reddit/search/submission/"
PARALLEL_SEARCH_API_URL = "https://api.parallel.ai/v1beta/search"
TAVILY_SEARCH_API_URL = "https://api.tavily.com/search"
ANTHROPIC_BASE_URL = "https://www.anthropic.com"
ANTHROPIC_NEWS_PAGE_URL = "https://www.anthropic.com/news"

# Model & Audio Defaults
DEFAULT_GROQ_MODEL = "openai/gpt-oss-20b"
BACKUP_GROQ_MODEL = "openai/gpt-oss-120b"
DEFAULT_ANCHOR_VOICE = "en-US-AndrewNeural"
AUDIO_STORAGE_BUCKET = "audio-briefings"
DEFAULT_BRIEFING_TYPE = "top_news"
DAILY_BRIEFING_UTC_OFFSET_HOURS = 5.5  # IST (UTC+05:30) daily edition boundary

# Crawler Channels
ALL_CRAWLER_CHANNELS: tuple[str, ...] = (
    "anthropic",
    "reddit",
    "tech_feeds",
    "web_news",
    "hackernews",
    "gitradar",
    "arxiv",
)

# Anthropic Feeds & Category Exclusions
ANTHROPIC_RSS_FEEDS: tuple[str, ...] = (
    "https://raw.githubusercontent.com/Olshansk/rss-feeds/main/feeds/feed_anthropic_news.xml",
    "https://raw.githubusercontent.com/Olshansk/rss-feeds/main/feeds/feed_anthropic_engineering.xml",
)
ANTHROPIC_CATEGORY_SLUGS: frozenset[str] = frozenset(
    {
        "/news/announcements",
        "/news/features",
        "/news/policy",
        "/news/product",
        "/news/research",
        "/news/company",
    }
)

# arXiv Feeds & Atom Query Fallback
ARXIV_RSS_FEEDS: tuple[str, ...] = (
    "https://rss.arxiv.org/rss/cs.AI",
    "https://rss.arxiv.org/rss/cs.LG",
    "https://rss.arxiv.org/rss/cs.CL",
    "https://rss.arxiv.org/rss/cs.CV",
    "https://rss.arxiv.org/rss/cs.SE",
    "https://rss.arxiv.org/rss/cs.RO",
)
ARXIV_ATOM_QUERY_URL = (
    "https://export.arxiv.org/api/query"
    "?search_query=cat:cs.AI+OR+cat:cs.LG+OR+cat:cs.CL+OR+cat:cs.CV+OR+cat:cs.SE+OR+cat:cs.RO"
    "&sortBy=submittedDate&sortOrder=descending&max_results=16"
)

# Global & Indian AI Newsroom RSS Feeds
GLOBAL_AI_AND_TECH_FEEDS: tuple[tuple[str, str], ...] = (
    ("OpenAI", "https://openai.com/news/rss.xml"),
    ("Google DeepMind", "https://deepmind.google/blog/rss.xml"),
    ("Hugging Face", "https://huggingface.co/blog/feed.xml"),
    ("TechCrunch AI", "https://techcrunch.com/category/artificial-intelligence/feed/"),
    ("The Verge AI", "https://www.theverge.com/rss/ai-artificial-intelligence/index.xml"),
    ("MIT Tech Review", "https://www.technologyreview.com/topic/artificial-intelligence/feed"),
    ("Cloudflare", "https://blog.cloudflare.com/rss/"),
    ("Simon Willison", "https://simonwillison.net/atom/everything/"),
)

# Tuple format: (publisher_name, feed_url, require_ai_relevance_filter)
INDIAN_AI_FEEDS: tuple[tuple[str, str, bool], ...] = (
    ("Analytics India Mag", "https://analyticsindiamag.com/feed/", False),
    ("Inc42 India AI", "https://inc42.com/feed/", True),
    ("ET Tech India AI", "https://economictimes.indiatimes.com/tech/rssfeeds/13357270.cms", True),
    ("MediaNama India AI", "https://www.medianama.com/feed/", True),
)

# Web News Search Queries & Breaking RSS Feeds
BREAKING_TECH_FEEDS: tuple[tuple[str, str], ...] = (
    ("Wired AI", "https://www.wired.com/feed/tag/ai/latest/rss"),
    ("Ars Technica", "https://feeds.arstechnica.com/arstechnica/technology-lab"),
    (
        "India AI News",
        "https://news.google.com/rss/search?q=(India+AI+OR+IndiaAI+OR+Sarvam+AI+OR+Krutrim+OR+BharatGen+OR+%22Indian+AI%22)+when:2d&hl=en-IN&gl=IN&ceid=IN:en",
    ),
    (
        "Global AI News",
        "https://news.google.com/rss/search?q=(AI+OR+OpenAI+OR+Anthropic+OR+Nvidia+OR+DeepMind+OR+LLM)+when:1d&hl=en-US&gl=US&ceid=US:en",
    ),
)
WEB_NEWS_GLOBAL_QUERY = "latest AI software engineering developer tools model releases news today"
WEB_NEWS_INDIA_QUERY = (
    "latest India AI startups IndiaAI Mission Sarvam Krutrim BharatGen tech news today"
)
PARALLEL_SEARCH_QUERIES: tuple[str, ...] = (
    "AI news OpenAI Anthropic Google DeepMind Nvidia today",
    "India AI news IndiaAI Mission Sarvam AI Krutrim Indian AI startups today",
    "software engineering developer tools release today",
)

# Reddit Communities
TARGET_SUBREDDITS: tuple[str, ...] = (
    "LocalLLaMA",
    "MachineLearning",
    "ClaudeAI",
    "artificial",
    "OpenAI",
    "programming",
)

# Content Filtering & Quality Keywords
HN_TECH_KEYWORDS: tuple[str, ...] = (
    "ai",
    "llm",
    "gpt",
    "claude",
    "gemini",
    "llama",
    "deepseek",
    "openai",
    "anthropic",
    "agent",
    "machine learning",
    "neural",
    "transformer",
    "inference",
    "vllm",
    "cuda",
    "gpu",
    "compiler",
    "rust",
    "python",
    "typescript",
    "javascript",
    "next.js",
    "react",
    "postgres",
    "sqlite",
    "database",
    "kubernetes",
    "docker",
    "linux",
    "wasm",
    "webassembly",
    "devtools",
    "github",
    "git",
    "open source",
    "distributed",
    "systems",
    "kernel",
    "api",
    "benchmark",
    "vector",
    "cloud",
    "model",
    "code",
    "programming",
    "developer",
    "software",
    "web",
    "security",
    "browser",
)

INDIA_AI_MATCH_KEYWORDS: tuple[str, ...] = (
    "india",
    "indiaai",
    "sarvam",
    "krutrim",
    "bharatgen",
    "bengaluru",
    "bangalore",
    "meity",
    "analyticsindiamag",
    "inc42",
    "medianama",
    "economictimes",
)

BOILERPLATE_SUMMARY_PHRASES: tuple[str, ...] = (
    "published on ",
    "read the full ",
    "open the original source",
    "full benchmarks and implementation details",
    "early details highlight",
    "key details highlight",
    "visit the link",
    "click to read",
    "this shift could shape how developers",
    "could influence how developers and tech teams build next",
)

SKIP_IMAGE_SUBSTRINGS: tuple[str, ...] = (
    "icon",
    "logo",
    "avatar",
    "pixel",
    "badge",
    ".svg",
)

# Editorial Filter Agent Settings
EDITORIAL_RECENT_LOOKBACK_HOURS = 72
EDITORIAL_PUBLISH_DEDUP_HOURS = 48
EDITORIAL_TITLE_SIMILARITY_THRESHOLD = 0.58
EDITORIAL_SOURCE_PRIORITY: dict[str, int] = {
    "anthropic": 6,
    "arxiv": 5,
    "github": 4,
    "rss": 3,
    "hackernews": 2,
    "reddit": 1,
    "friend": 3,
}
MIXED_INFO_TITLE_PATTERNS: tuple[str, ...] = (
    "weekly roundup",
    "daily roundup",
    "news roundup",
    "tech roundup",
    "ai roundup",
    "this week in ",
    "things you missed",
    "morning briefing",
    "daily digest",
    "weekly digest",
    "newsletter",
    "podcast episode",
    "link dump",
    "icymi",
)
UNNECESSARY_TITLE_PATTERNS: tuple[str, ...] = (
    "sponsored",
    "webinar",
    "register now",
    "hiring ",
    "we're hiring",
    "black friday",
    "cyber monday",
    "best deals",
    "discount code",
    "promo code",
    "gift guide",
)
