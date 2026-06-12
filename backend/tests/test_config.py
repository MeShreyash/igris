import pytest
from pydantic import ValidationError

from app.core.config import Settings


def test_production_configuration_accepts_explicit_safe_values() -> None:
    settings = Settings(
        ENVIRONMENT="production",
        DEBUG="false",
        SECRET_KEY="production-secret",
        ALLOWED_ORIGINS="https://igris.vercel.app",
    )

    assert settings.app_env == "production"
    assert settings.debug is False
    assert settings.cors_origins == ["https://igris.vercel.app"]


@pytest.mark.parametrize(
    ("field", "value"),
    [
        ("DEBUG", "true"),
        ("ALLOWED_ORIGINS", "*"),
    ],
)
def test_production_configuration_rejects_unsafe_values(field: str, value: str) -> None:
    values = {
        "ENVIRONMENT": "production",
        "DEBUG": "false",
        "SECRET_KEY": "production-secret",
        "ALLOWED_ORIGINS": "https://igris.vercel.app",
        field: value,
    }

    with pytest.raises(ValidationError):
        Settings(**values)
