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

# Official AI Lab & Chipmaker Blogs (Guaranteed Top Priority in Tech Feeds)
AI_LAB_OFFICIAL_FEEDS: tuple[tuple[str, str], ...] = (
    ("OpenAI", "https://openai.com/news/rss.xml"),
    ("Google AI / Gemini", "https://blog.google/technology/ai/rss/"),
    ("Nvidia Newsroom", "https://nvidianews.nvidia.com/releases.xml"),
    ("Google DeepMind", "https://deepmind.google/blog/rss.xml"),
    ("Nvidia Blog", "https://blogs.nvidia.com/feed/"),
    ("Hugging Face", "https://huggingface.co/blog/feed.xml"),
)

# Global Tech Newsrooms
GLOBAL_AI_AND_TECH_FEEDS: tuple[tuple[str, str], ...] = (
    ("TechCrunch", "https://techcrunch.com/feed/"),
    ("The Verge", "https://www.theverge.com/rss/index.xml"),
    ("Ars Technica", "https://feeds.arstechnica.com/arstechnica/technology-lab"),
    (
        "CNBC Tech",
        "https://search.cnbc.com/rs/search/combinedcms/view.xml?partnerId=wrss01&id=19854910",
    ),
    ("BBC Technology", "https://feeds.bbci.co.uk/news/technology/rss.xml"),
    ("The Guardian Tech", "https://www.theguardian.com/uk/technology/rss"),
    ("MIT Tech Review", "https://www.technologyreview.com/feed/"),
    ("The Register", "https://www.theregister.com/headlines.atom"),
    ("Cloudflare", "https://blog.cloudflare.com/rss/"),
)

# Tuple format: (publisher_name, feed_url, require_ai_relevance_filter)
INDIAN_AI_FEEDS: tuple[tuple[str, str, bool], ...] = (
    ("Indian Express Tech", "https://indianexpress.com/section/technology/feed/", True),
    (
        "The Hindu Sci-Tech",
        "https://www.thehindu.com/sci-tech/technology/feeder/default.rss",
        True,
    ),
    ("NDTV Gadgets360", "https://feeds.feedburner.com/gadgets360-latest", True),
    ("Analytics India Mag", "https://analyticsindiamag.com/feed/", False),
    ("ET Tech India", "https://economictimes.indiatimes.com/tech/rssfeeds/13357270.cms", True),
    ("Inc42 India Tech", "https://inc42.com/feed/", True),
    ("MediaNama India", "https://www.medianama.com/feed/", True),
)

# Web News Search Queries & Breaking Global Press RSS Feeds
BREAKING_TECH_FEEDS: tuple[tuple[str, str], ...] = (
    (
        "AI Giants Breaking",
        "https://news.google.com/rss/search?q=(%22Google+Gemini%22+OR+OpenAI+OR+Anthropic+OR+Claude+OR+DeepSeek+OR+Nvidia)+when:1d&hl=en-US&gl=US&ceid=US:en",
    ),
    (
        "India Top Press Tech",
        "https://news.google.com/rss/search?q=(site:ndtv.com+OR+site:indianexpress.com+OR+site:thehindu.com)+(AI+OR+Gemini+OR+OpenAI+OR+Anthropic+OR+DeepSeek+OR+Nvidia+OR+tech)+when:2d&hl=en-IN&gl=IN&ceid=IN:en",
    ),
    (
        "Global Big Tech",
        "https://news.google.com/rss/search?q=(Apple+OR+Google+OR+Microsoft+OR+Meta+OR+Nvidia+OR+OpenAI+OR+Anthropic+OR+DeepSeek+OR+semiconductor)+when:1d&hl=en-US&gl=US&ceid=US:en",
    ),
    ("Wired AI", "https://www.wired.com/feed/tag/ai/latest/rss"),
    ("VentureBeat", "https://venturebeat.com/feed/"),
    (
        "Global Breaking Tech",
        "https://news.google.com/rss/search?q=(cybersecurity+OR+quantum+computing+OR+robotics+OR+SpaceX+OR+cloud+outage+OR+tech+acquisition)+when:1d&hl=en-US&gl=US&ceid=US:en",
    ),
    (
        "India Tech & AI",
        "https://news.google.com/rss/search?q=(India+AI+OR+IndiaAI+OR+Sarvam+AI+OR+Krutrim+OR+India+semiconductor+OR+Bengaluru+tech)+when:2d&hl=en-IN&gl=IN&ceid=IN:en",
    ),
    ("Wired Tech", "https://www.wired.com/feed/category/gear/latest/rss"),
    ("IEEE Spectrum", "https://spectrum.ieee.org/feeds/feed.rss"),
)
WEB_NEWS_GLOBAL_QUERY = "top breaking Google Gemini, OpenAI, Anthropic, DeepSeek, Nvidia, Big Tech, semiconductors, and cybersecurity news today"
WEB_NEWS_INDIA_QUERY = "latest India tech and AI news from NDTV, Indian Express, The Hindu, IndiaAI Mission, semiconductors, and startups today"
PARALLEL_SEARCH_QUERIES: tuple[str, ...] = (
    "breaking Google Gemini OpenAI Anthropic Claude DeepSeek Nvidia news today",
    "major global tech news Apple Google Microsoft Meta cybersecurity cloud robotics today",
    "India tech and AI news NDTV Indian Express The Hindu IndiaAI semiconductors startups today",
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
    "ndtv",
    "gadgets360",
    "indianexpress",
    "thehindu",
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
    "rss": 5,
    "github": 4,
    "arxiv": 3,
    "hackernews": 3,
    "reddit": 1,
    "friend": 4,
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
