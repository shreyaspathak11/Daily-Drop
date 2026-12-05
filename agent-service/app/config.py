from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    supabase_url: str = ""
    supabase_service_role_key: str = ""

    groq_api_key: str = ""
    groq_model: str = "openai/gpt-oss-20b"

    admin_api_key: str = "change-me-shared-admin-secret"
    web_app_url: str = "http://localhost:3000"
    github_token: str = ""

    # Web news search APIs (falls back to Wired/Ars/Google News RSS if unset)
    parallel_api_key: str = ""
    tavily_api_key: str = ""

    max_candidates_per_fetcher: int = 8
    cors_origins: str = "http://localhost:3000"

    @property
    def cors_origin_list(self) -> list[str]:
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]

    @property
    def is_supabase_configured(self) -> bool:
        return bool(
            self.supabase_url
            and self.supabase_service_role_key
            and "your-project-id" not in self.supabase_url
        )


@lru_cache
def get_settings() -> Settings:
    return Settings()
