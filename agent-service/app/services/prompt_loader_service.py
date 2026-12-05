from pathlib import Path


class PromptLoaderService:
    """Loads and caches Markdown system prompts from app/prompts/."""

    def __init__(self, prompts_dir: Path | None = None) -> None:
        self.prompts_dir = prompts_dir or (Path(__file__).resolve().parent.parent / "prompts")
        self._cache: dict[str, str] = {}

    def load(self, filename: str) -> str:
        if filename not in self._cache:
            prompt_path = self.prompts_dir / filename
            self._cache[filename] = prompt_path.read_text(encoding="utf-8").strip()
        return self._cache[filename]
