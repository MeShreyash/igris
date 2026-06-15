from uuid import UUID

import pytest
from fastapi import HTTPException

from app.core.identity import SYSTEM_USER_ID, normalize_user_id, resolve_user_id


def test_beta_identity_is_deterministic_and_distinct() -> None:
    user_a = normalize_user_id("beta-user-alpha")
    user_b = normalize_user_id("beta-user-bravo")

    assert isinstance(user_a, UUID)
    assert user_a == normalize_user_id("beta-user-alpha")
    assert user_a != user_b


def test_invalid_beta_identity_is_rejected() -> None:
    with pytest.raises(HTTPException):
        normalize_user_id("../unsafe")


def test_development_without_header_uses_legacy_user(monkeypatch) -> None:
    monkeypatch.setattr("app.core.identity.settings.app_env", "development")
    assert resolve_user_id(None) == SYSTEM_USER_ID


def test_production_requires_beta_identity(monkeypatch) -> None:
    monkeypatch.setattr("app.core.identity.settings.app_env", "production")
    with pytest.raises(HTTPException) as error:
        resolve_user_id(None)
    assert error.value.status_code == 400
