import asyncio

from fastapi import Response

import app.main as main_module
from app.main import _build_health_payload


def test_health_check_payload() -> None:
    assert _build_health_payload(redis_connected=True, database_connected=True) == {
        "status": "ok",
        "environment": "development",
        "redis": "connected",
        "database": "connected",
        "version": "0.2.0",
    }


def test_health_check_payload_is_degraded_when_database_is_unavailable() -> None:
    assert _build_health_payload(redis_connected=True, database_connected=False)["status"] == "degraded"


def test_readiness_returns_503_when_dependency_is_unavailable(monkeypatch) -> None:
    async def dependency_health() -> tuple[bool, bool]:
        return False, True

    monkeypatch.setattr(main_module, "_dependency_health", dependency_health)
    response = Response()

    payload = asyncio.run(main_module.readiness_check(response))

    assert response.status_code == 503
    assert payload["status"] == "degraded"
    assert payload["redis"] == "disconnected"
