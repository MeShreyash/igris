from __future__ import annotations

from functools import lru_cache
from typing import Annotated, Literal

from pydantic import AliasChoices, Field, ValidationInfo, field_validator, model_validator
from pydantic_settings import BaseSettings, NoDecode, SettingsConfigDict


class Settings(BaseSettings):
    app_name: str = Field(default="Igris API", alias="APP_NAME")
    app_env: Literal["development", "staging", "production", "test"] = Field(
        default="development",
        validation_alias=AliasChoices("ENVIRONMENT", "APP_ENV"),
        serialization_alias="ENVIRONMENT",
    )
    debug: bool = Field(default=True, alias="DEBUG")
    api_v1_prefix: str = Field(
        default="/api/v1",
        validation_alias=AliasChoices("API_VERSION", "API_V1_PREFIX"),
        serialization_alias="API_VERSION",
    )
    api_version: str = Field(default="0.2.0", alias="APP_VERSION")
    database_url: str = Field(
        default="postgresql+asyncpg://igris:igris@localhost:5432/igris",
        alias="DATABASE_URL",
    )
    secret_key: str = Field(default="change-me-in-production", alias="SECRET_KEY")
    access_token_expire_minutes: int = Field(default=1440, alias="ACCESS_TOKEN_EXPIRE_MINUTES")
    openai_api_key: str | None = Field(default=None, alias="OPENAI_API_KEY")
    openai_model: str = Field(default="gpt-5-mini", alias="OPENAI_MODEL")
    redis_url: str = Field(default="redis://localhost:6379/0", alias="REDIS_URL")
    redis_prefix: str = Field(default="igris", alias="REDIS_PREFIX")
    redis_required: bool = Field(default=True, alias="REDIS_REQUIRED")
    redis_pool_max_connections: int = Field(default=100, alias="REDIS_POOL_MAX_CONNECTIONS")
    redis_socket_timeout_seconds: float = Field(default=5.0, alias="REDIS_SOCKET_TIMEOUT_SECONDS")
    redis_connect_timeout_seconds: float = Field(default=5.0, alias="REDIS_CONNECT_TIMEOUT_SECONDS")
    redis_health_check_interval_seconds: int = Field(default=30, alias="REDIS_HEALTH_CHECK_INTERVAL_SECONDS")
    redis_operation_retries: int = Field(default=3, alias="REDIS_OPERATION_RETRIES")
    redis_retry_backoff_seconds: float = Field(default=0.25, alias="REDIS_RETRY_BACKOFF_SECONDS")
    redis_stream_maxlen: int = Field(default=10000, alias="REDIS_STREAM_MAXLEN")
    redis_lock_ttl_seconds: int = Field(default=30, alias="REDIS_LOCK_TTL_SECONDS")
    timeline_rebuild_lock_seconds: int = Field(default=60, alias="TIMELINE_REBUILD_LOCK_SECONDS")
    reschedule_stream: str = Field(default="igris:queue:reschedule", alias="RESCHEDULE_STREAM")
    notification_stream: str = Field(default="igris:queue:notification", alias="NOTIFICATION_STREAM")
    stats_stream: str = Field(default="igris:queue:stats", alias="STATS_STREAM")
    assistant_stream: str = Field(default="igris:queue:assistant", alias="ASSISTANT_STREAM")
    cors_origins: Annotated[list[str], NoDecode] = Field(
        default_factory=list,
        validation_alias=AliasChoices("ALLOWED_ORIGINS", "CORS_ORIGINS"),
        serialization_alias="ALLOWED_ORIGINS",
    )
    default_sleep_start: str = Field(default="23:00", alias="DEFAULT_SLEEP_START")
    default_sleep_end: str = Field(default="07:00", alias="DEFAULT_SLEEP_END")
    default_job_start: str = Field(default="09:00", alias="DEFAULT_JOB_START")
    default_job_end: str = Field(default="17:00", alias="DEFAULT_JOB_END")
    max_productive_minutes_per_day: int = Field(default=540, alias="MAX_PRODUCTIVE_MINUTES_PER_DAY")
    default_buffer_minutes: int = Field(default=15, alias="DEFAULT_BUFFER_MINUTES")
    auto_create_tables: bool = Field(default=True, alias="AUTO_CREATE_TABLES")
    require_database: bool = Field(default=True, alias="REQUIRE_DATABASE")
    db_pool_size: int = Field(default=10, alias="DB_POOL_SIZE")
    db_max_overflow: int = Field(default=20, alias="DB_MAX_OVERFLOW")
    db_pool_timeout_seconds: int = Field(default=30, alias="DB_POOL_TIMEOUT_SECONDS")
    db_pool_recycle_seconds: int = Field(default=1800, alias="DB_POOL_RECYCLE_SECONDS")
    request_timeout_seconds: int = Field(default=30, alias="REQUEST_TIMEOUT_SECONDS")
    scheduler_timeout_seconds: int = Field(default=20, alias="SCHEDULER_TIMEOUT_SECONDS")
    log_level: str = Field(default="INFO", alias="LOG_LEVEL")
    railway_environment_name: str | None = Field(default=None, alias="RAILWAY_ENVIRONMENT_NAME")
    priority_weight: float = Field(default=4.0, alias="PRIORITY_WEIGHT")
    urgency_weight: float = Field(default=3.0, alias="URGENCY_WEIGHT")
    deadline_weight: float = Field(default=2.0, alias="DEADLINE_WEIGHT")
    age_penalty_weight: float = Field(default=1.0, alias="AGE_PENALTY_WEIGHT")
    deadline_soft_threshold_days: float = Field(default=2.0, alias="DEADLINE_SOFT_THRESHOLD_DAYS")
    yellow_duration_threshold: float = Field(default=0.8, alias="YELLOW_DURATION_THRESHOLD")
    yellow_deadline_ratio: float = Field(default=0.2, alias="YELLOW_DEADLINE_RATIO")
    default_schedule_horizon_days: int = Field(default=5, alias="DEFAULT_SCHEDULE_HORIZON_DAYS")
    schedule_day_start_hour: int = Field(default=7, alias="SCHEDULE_DAY_START_HOUR")
    schedule_day_end_hour: int = Field(default=22, alias="SCHEDULE_DAY_END_HOUR")
    schedule_buffer_minutes: int = Field(default=15, alias="SCHEDULE_BUFFER_MINUTES")
    minimum_split_minutes: int = Field(default=30, alias="MINIMUM_SPLIT_MINUTES")
    high_energy_morning_end_hour: int = Field(default=12, alias="HIGH_ENERGY_MORNING_END_HOUR")
    medium_energy_afternoon_end_hour: int = Field(default=17, alias="MEDIUM_ENERGY_AFTERNOON_END_HOUR")
    adaptive_priority_weight: float = Field(default=0.24, alias="ADAPTIVE_PRIORITY_WEIGHT")
    adaptive_urgency_weight: float = Field(default=0.18, alias="ADAPTIVE_URGENCY_WEIGHT")
    adaptive_completion_likelihood_weight: float = Field(
        default=0.18,
        alias="ADAPTIVE_COMPLETION_LIKELIHOOD_WEIGHT",
    )
    adaptive_energy_alignment_weight: float = Field(
        default=0.12,
        alias="ADAPTIVE_ENERGY_ALIGNMENT_WEIGHT",
    )
    adaptive_focus_alignment_weight: float = Field(
        default=0.09,
        alias="ADAPTIVE_FOCUS_ALIGNMENT_WEIGHT",
    )
    adaptive_goal_importance_weight: float = Field(
        default=0.08,
        alias="ADAPTIVE_GOAL_IMPORTANCE_WEIGHT",
    )
    adaptive_consistency_boost_weight: float = Field(
        default=0.06,
        alias="ADAPTIVE_CONSISTENCY_BOOST_WEIGHT",
    )
    adaptive_fatigue_penalty_weight: float = Field(
        default=0.03,
        alias="ADAPTIVE_FATIGUE_PENALTY_WEIGHT",
    )
    adaptive_context_switch_penalty_weight: float = Field(
        default=0.02,
        alias="ADAPTIVE_CONTEXT_SWITCH_PENALTY_WEIGHT",
    )
    adaptive_daily_workload_density_cap: float = Field(
        default=0.86,
        alias="ADAPTIVE_DAILY_WORKLOAD_DENSITY_CAP",
    )
    adaptive_default_deep_work_cap_minutes: int = Field(
        default=180,
        alias="ADAPTIVE_DEFAULT_DEEP_WORK_CAP_MINUTES",
    )
    adaptive_overflow_critical_deadline_hours: int = Field(
        default=24,
        alias="ADAPTIVE_OVERFLOW_CRITICAL_DEADLINE_HOURS",
    )
    adaptive_overflow_spill_threshold: float = Field(
        default=0.7,
        alias="ADAPTIVE_OVERFLOW_SPILL_THRESHOLD",
    )
    adaptive_min_window_minutes: int = Field(default=15, alias="ADAPTIVE_MIN_WINDOW_MINUTES")
    adaptive_slack_minutes: int = Field(default=25, alias="ADAPTIVE_SLACK_MINUTES")
    adaptive_recovery_skip_threshold: int = Field(
        default=3,
        alias="ADAPTIVE_RECOVERY_SKIP_THRESHOLD",
    )
    adaptive_recovery_overflow_threshold: int = Field(
        default=3,
        alias="ADAPTIVE_RECOVERY_OVERFLOW_THRESHOLD",
    )

    model_config = SettingsConfigDict(
        env_file=(".env", ".env.local"),
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    @field_validator("debug", mode="before")
    @classmethod
    def parse_debug(cls, value: bool | str) -> bool:
        if isinstance(value, bool):
            return value
        normalized = value.strip().lower()
        if normalized in {"1", "true", "yes", "on", "debug", "development"}:
            return True
        if normalized in {"0", "false", "no", "off", "release", "production"}:
            return False
        return True

    @field_validator("database_url", mode="before")
    @classmethod
    def normalize_database_url(cls, value: str) -> str:
        if value.startswith("postgresql+psycopg://"):
            return value.replace("postgresql+psycopg://", "postgresql+asyncpg://", 1)
        if value.startswith("postgresql://"):
            return value.replace("postgresql://", "postgresql+asyncpg://", 1)
        return value

    @field_validator("cors_origins", mode="before")
    @classmethod
    def split_cors_origins(cls, value: str | list[str]) -> list[str]:
        if isinstance(value, str):
            return [item.strip() for item in value.split(",") if item.strip()]
        return value

    @field_validator("log_level", mode="before")
    @classmethod
    def normalize_log_level(cls, value: str) -> str:
        return value.upper().strip()

    @field_validator("api_v1_prefix", mode="before")
    @classmethod
    def normalize_api_prefix(cls, value: str) -> str:
        normalized = value.strip()
        if not normalized:
            return "/api/v1"
        if normalized.startswith("/"):
            return normalized
        if normalized.startswith("v"):
            return f"/api/{normalized}"
        return f"/{normalized}"

    @model_validator(mode="after")
    def validate_runtime_configuration(self) -> "Settings":
        if self.app_env == "production" and self.secret_key == "change-me-in-production":
            raise ValueError("SECRET_KEY must be set in production")
        if self.app_env == "production" and not self.cors_origins:
            raise ValueError("CORS_ORIGINS must be configured in production")
        if self.app_env == "production" and self.debug:
            raise ValueError("DEBUG must be false in production")
        if self.app_env == "production" and "*" in self.cors_origins:
            raise ValueError("Wildcard CORS origins are not allowed in production")
        if self.request_timeout_seconds < 5:
            raise ValueError("REQUEST_TIMEOUT_SECONDS must be at least 5")
        if self.scheduler_timeout_seconds < 5:
            raise ValueError("SCHEDULER_TIMEOUT_SECONDS must be at least 5")
        if self.redis_required and not self.redis_url.strip():
            raise ValueError("REDIS_URL is required when REDIS_REQUIRED=true")
        return self


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
