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

    llm_provider: str = "groq"
    groq_api_key: str = ""
    groq_model: str = "openai/gpt-oss-20b"

    openai_api_key: str = ""
    openai_model: str = "gpt-4o-mini"

    gemini_api_key: str = ""
    gemini_model: str = "gemini-2.0-flash"

    admin_api_key: str = "change-me-shared-admin-secret"
    web_app_url: str = "http://localhost:3000"
    github_token: str = ""
    reddit_client_id: str = ""
    reddit_client_secret: str = ""

    # Optional Global Web News Search APIs (uses Wired/Ars/Google News RSS if unset)
    parallel_api_key: str = ""
    tavily_api_key: str = ""
    brave_api_key: str = ""
    currents_api_key: str = ""

    daily_token_limit: int = 100000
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

