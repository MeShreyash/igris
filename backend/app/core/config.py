from __future__ import annotations

from functools import lru_cache

from pydantic import Field, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    app_name: str = Field(default="Igris API", alias="APP_NAME")
    app_env: str = Field(default="development", alias="APP_ENV")
    debug: bool = Field(default=True, alias="DEBUG")
    api_v1_prefix: str = Field(default="/api/v1", alias="API_V1_PREFIX")
    database_url: str = Field(
        default="postgresql+psycopg://igris:igris@localhost:5432/igris",
        alias="DATABASE_URL",
    )
    secret_key: str = Field(default="change-me-in-production", alias="SECRET_KEY")
    access_token_expire_minutes: int = Field(default=1440, alias="ACCESS_TOKEN_EXPIRE_MINUTES")
    openai_api_key: str | None = Field(default=None, alias="OPENAI_API_KEY")
    openai_model: str = Field(default="gpt-5-mini", alias="OPENAI_MODEL")
    cors_origins: list[str] = Field(default_factory=list, alias="CORS_ORIGINS")
    default_sleep_start: str = Field(default="23:00", alias="DEFAULT_SLEEP_START")
    default_sleep_end: str = Field(default="07:00", alias="DEFAULT_SLEEP_END")
    default_job_start: str = Field(default="09:00", alias="DEFAULT_JOB_START")
    default_job_end: str = Field(default="17:00", alias="DEFAULT_JOB_END")
    max_productive_minutes_per_day: int = Field(default=540, alias="MAX_PRODUCTIVE_MINUTES_PER_DAY")
    default_buffer_minutes: int = Field(default=15, alias="DEFAULT_BUFFER_MINUTES")

    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", case_sensitive=False)

    @field_validator("cors_origins", mode="before")
    @classmethod
    def split_cors_origins(cls, value: str | list[str]) -> list[str]:
        if isinstance(value, str):
            return [item.strip() for item in value.split(",") if item.strip()]
        return value


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
