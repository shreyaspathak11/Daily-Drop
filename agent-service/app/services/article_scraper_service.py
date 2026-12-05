import html
import re
from urllib.parse import urljoin, urlparse

from bs4 import BeautifulSoup
import httpx

from app.config.constants import BOT_USER_AGENT, SKIP_IMAGE_SUBSTRINGS
from app.models.crawler import CandidateStory


class ArticleScraperService:
    """Fetches readable article context and og:image metadata from external URLs."""

    def _extract_og_image(
        self,
        soup: BeautifulSoup,
        base_url: str,
        fallback_img_tag: bool = False,
    ) -> str | None:
        og = (
            soup.find("meta", attrs={"property": "og:image"})
            or soup.find("meta", attrs={"name": "twitter:image"})
            or soup.find("meta", attrs={"property": "twitter:image"})
        )
        if og and og.get("content"):
            return urljoin(base_url, str(og.get("content")).strip())

        if fallback_img_tag:
            for img in soup.find_all("img", src=True):
                src = str(img.get("src", "")).strip()
                if not src or src.startswith("data:"):
                    continue
                if any(skip in src.lower() for skip in SKIP_IMAGE_SUBSTRINGS):
                    continue
                return urljoin(base_url, src)
        return None

    def _extract_paragraphs(self, soup: BeautifulSoup, max_paragraphs: int = 8) -> list[str]:
        paragraphs = [
            re.sub(r"\s+", " ", p.get_text(" ", strip=True))
            for p in soup.find_all("p")
        ]
        return [
            p
            for p in paragraphs
            if 50 <= len(p) <= 500
            and "cookie" not in p.lower()
            and "arxivlabs" not in p.lower()
        ][:max_paragraphs]

    async def scrape_article(
        self,
        url: str,
        timeout: float = 12.0,
    ) -> tuple[str, str, str | None]:
        """Returns (title, readable_text, og_image_url) for a single URL."""
        fallback_title = urlparse(url).netloc or url
        try:
            async with httpx.AsyncClient(timeout=timeout, follow_redirects=True) as client:
                response = await client.get(url, headers={"User-Agent": BOT_USER_AGENT})
                response.raise_for_status()
                raw_html = response.text
        except httpx.HTTPError:
            return fallback_title, "", None

        soup = BeautifulSoup(raw_html[:180000], "html.parser")
        for tag in soup(["script", "style", "nav", "footer", "noscript", "svg"]):
            tag.decompose()

        og_title = soup.find("meta", attrs={"property": "og:title"})
        title = (
            (og_title.get("content") if og_title else None)
            or (soup.title.string if soup.title and soup.title.string else None)
            or fallback_title
        )
        title = str(title).strip()[:180]
        image_url = self._extract_og_image(soup, url)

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
        fallback_img_tag: bool = False,
        skip_domains: tuple[str, ...] = (),
    ) -> CandidateStory:
        """Enriches a crawled CandidateStory with readable body text and og:image."""
        if any(domain in story.url for domain in skip_domains):
            return story
        if image_only and story.og_image_url:
            return story

        try:
            response = await client.get(
                story.url,
                headers={"User-Agent": BOT_USER_AGENT},
                timeout=timeout,
                follow_redirects=True,
            )
            if not response.is_success or "text/html" not in response.headers.get("content-type", ""):
                return story

            soup = BeautifulSoup(response.text[:150000], "html.parser")
            for tag in soup(["script", "style", "nav", "footer", "noscript", "svg"]):
                tag.decompose()

            if not story.og_image_url:
                story.og_image_url = self._extract_og_image(
                    soup,
                    story.url,
                    fallback_img_tag=fallback_img_tag,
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
