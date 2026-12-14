import html
import json
import re
from urllib.parse import urljoin, urlparse

from bs4 import BeautifulSoup
import httpx

from app.config.constants import BOT_USER_AGENT, SKIP_IMAGE_SUBSTRINGS
from app.models.crawler import CandidateStory

_GITHUB_REPO_RE = re.compile(r"^/([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)(?:/|$)")
_ARXIV_ID_RE = re.compile(r"arxiv\.org/(?:abs|pdf)/(\d{4}\.\d{4,5})", flags=re.IGNORECASE)


class ArticleScraperService:
    """Fetches readable article context and rich image metadata (OG, JSON-LD, GitHub, arXiv)."""

    def infer_platform_image(self, url: str) -> str | None:
        """Returns deterministic free preview cards for GitHub repos and arXiv papers."""
        parsed = urlparse(url or "")
        host = parsed.netloc.lower().replace("www.", "")
        if host == "github.com":
            match = _GITHUB_REPO_RE.match(parsed.path)
            if match:
                owner, repo = match.group(1), match.group(2).removesuffix(".git")
                if owner.lower() not in {
                    "topics",
                    "search",
                    "explore",
                    "trending",
                    "orgs",
                    "users",
                }:
                    return f"https://opengraph.githubassets.com/1/{owner}/{repo}"
        return None

    def _extract_json_ld_image(self, soup: BeautifulSoup, base_url: str) -> str | None:
        for script in soup.find_all("script", attrs={"type": "application/ld+json"}):
            raw = (script.string or "").strip()
            if not raw:
                continue
            try:
                data = json.loads(raw)
            except Exception:
                continue
            candidates = data if isinstance(data, list) else [data]
            for item in candidates:
                if not isinstance(item, dict):
                    continue
                image = item.get("image") or item.get("thumbnailUrl")
                if isinstance(image, str) and image.strip():
                    return urljoin(base_url, image.strip())
                if isinstance(image, dict) and image.get("url"):
                    return urljoin(base_url, str(image["url"]).strip())
                if isinstance(image, list) and image:
                    first = image[0]
                    if isinstance(first, str) and first.strip():
                        return urljoin(base_url, first.strip())
                    if isinstance(first, dict) and first.get("url"):
                        return urljoin(base_url, str(first["url"]).strip())
        return None

    def _extract_og_image(
        self,
        soup: BeautifulSoup,
        base_url: str,
        fallback_img_tag: bool = True,
    ) -> str | None:
        meta_candidates = (
            soup.find("meta", attrs={"property": "og:image:secure_url"}),
            soup.find("meta", attrs={"property": "og:image"}),
            soup.find("meta", attrs={"name": "twitter:image"}),
            soup.find("meta", attrs={"name": "twitter:image:src"}),
            soup.find("meta", attrs={"property": "twitter:image"}),
        )
        for tag in meta_candidates:
            if tag and tag.get("content"):
                value = str(tag.get("content")).strip()
                if value and not any(skip in value.lower() for skip in SKIP_IMAGE_SUBSTRINGS):
                    return urljoin(base_url, value)

        link_img = soup.find("link", attrs={"rel": "image_src"})
        if link_img and link_img.get("href"):
            return urljoin(base_url, str(link_img.get("href")).strip())

        json_ld_img = self._extract_json_ld_image(soup, base_url)
        if json_ld_img and not any(skip in json_ld_img.lower() for skip in SKIP_IMAGE_SUBSTRINGS):
            return json_ld_img

        platform_img = self.infer_platform_image(base_url)
        if platform_img:
            return platform_img

        if fallback_img_tag:
            scope = soup.find("article") or soup.find("main") or soup
            for img in scope.find_all("img", src=True):
                src = str(img.get("src", "")).strip()
                if not src or src.startswith("data:"):
                    continue
                if any(skip in src.lower() for skip in SKIP_IMAGE_SUBSTRINGS):
                    continue
                width = str(img.get("width") or "").strip()
                if width.isdigit() and int(width) < 180:
                    continue
                return urljoin(base_url, src)
        return None

    async def _check_hf_paper_thumbnail(self, client: httpx.AsyncClient, url: str) -> str | None:
        match = _ARXIV_ID_RE.search(url or "")
        if not match:
            return None
        paper_id = match.group(1)
        candidate = f"https://cdn-thumbnails.huggingface.co/social-thumbnails/papers/{paper_id}.png"
        try:
            resp = await client.head(candidate, timeout=4.0, follow_redirects=True)
            if resp.is_success:
                return candidate
        except httpx.HTTPError:
            return None
        return None

    def _extract_paragraphs(self, soup: BeautifulSoup, max_paragraphs: int = 8) -> list[str]:
        paragraphs = [re.sub(r"\s+", " ", p.get_text(" ", strip=True)) for p in soup.find_all("p")]
        return [
            p
            for p in paragraphs
            if 50 <= len(p) <= 500 and "cookie" not in p.lower() and "arxivlabs" not in p.lower()
        ][:max_paragraphs]

    async def scrape_article(
        self,
        url: str,
        timeout: float = 12.0,
    ) -> tuple[str, str, str | None]:
        """Returns (title, readable_text, og_image_url) for a single URL."""
        fallback_title = urlparse(url).netloc or url
        platform_img = self.infer_platform_image(url)
        try:
            async with httpx.AsyncClient(timeout=timeout, follow_redirects=True) as client:
                response = await client.get(url, headers={"User-Agent": BOT_USER_AGENT})
                response.raise_for_status()
                raw_html = response.text
                hf_thumb = (
                    await self._check_hf_paper_thumbnail(client, url)
                    if not platform_img and "arxiv.org" in url.lower()
                    else None
                )
        except httpx.HTTPError:
            return fallback_title, "", platform_img

        soup = BeautifulSoup(raw_html[:180000], "html.parser")
        json_ld_img = self._extract_json_ld_image(soup, url)
        for tag in soup(["script", "style", "nav", "footer", "noscript", "svg"]):
            tag.decompose()

        og_title = soup.find("meta", attrs={"property": "og:title"})
        title = (
            (og_title.get("content") if og_title else None)
            or (soup.title.string if soup.title and soup.title.string else None)
            or fallback_title
        )
        title = str(title).strip()[:180]
        image_url = (
            self._extract_og_image(soup, url, fallback_img_tag=True)
            or json_ld_img
            or hf_thumb
            or platform_img
        )

        parts: list[str] = []
        abstract_block = soup.find("blockquote", class_="abstract")
        if abstract_block:
            parts.append(abstract_block.get_text(" ", strip=True).replace("Abstract:", "").strip())

        meta_desc = soup.find("meta", attrs={"name": "description"}) or soup.find(
            "meta", attrs={"property": "og:description"}
        )
        if meta_desc and meta_desc.get("content"):
            parts.append(html.unescape(str(meta_desc.get("content")).strip()))

        scope = soup.find("article", class_="markdown-body") or soup
        parts.extend(self._extract_paragraphs(scope, max_paragraphs=10))
        return title, "\n".join(parts)[:3500], image_url

    async def enrich_story(
        self,
        client: httpx.AsyncClient,
        story: CandidateStory,
        *,
        timeout: float = 6.5,
        image_only: bool = False,
        fallback_img_tag: bool = True,
        skip_domains: tuple[str, ...] = (),
    ) -> CandidateStory:
        """Enriches a crawled CandidateStory with readable body text and best available image."""
        if not story.og_image_url:
            story.og_image_url = self.infer_platform_image(story.url)

        if any(domain in story.url for domain in skip_domains):
            return story
        if image_only and story.og_image_url:
            return story

        try:
            if not story.og_image_url and "arxiv.org" in story.url.lower():
                story.og_image_url = await self._check_hf_paper_thumbnail(client, story.url)
                if image_only and story.og_image_url:
                    return story

            response = await client.get(
                story.url,
                headers={"User-Agent": BOT_USER_AGENT},
                timeout=timeout,
                follow_redirects=True,
            )
            if not response.is_success or "text/html" not in response.headers.get(
                "content-type", ""
            ):
                return story

            soup = BeautifulSoup(response.text[:150000], "html.parser")
            json_ld_img = self._extract_json_ld_image(soup, story.url)
            for tag in soup(["script", "style", "nav", "footer", "noscript", "svg"]):
                tag.decompose()

            if not story.og_image_url:
                story.og_image_url = (
                    self._extract_og_image(
                        soup,
                        story.url,
                        fallback_img_tag=fallback_img_tag,
                    )
                    or json_ld_img
                )

            if image_only:
                return story

            parts: list[str] = []
            meta_desc = soup.find("meta", attrs={"name": "description"}) or soup.find(
                "meta", attrs={"property": "og:description"}
            )
            if meta_desc and meta_desc.get("content"):
                parts.append(html.unescape(str(meta_desc.get("content")).strip()))
            parts.extend(self._extract_paragraphs(soup, max_paragraphs=7))

            if parts:
                story.raw_content = f"{' '.join(parts)[:2600]}\n{story.raw_content[:350]}"
        except Exception:
            pass
        return story
