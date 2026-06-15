from __future__ import annotations

import re
import uuid

from fastapi import Header, HTTPException, Query, status

from app.core.config import settings

SYSTEM_USER_ID = uuid.UUID("00000000-0000-0000-0000-000000000001")
_SAFE_USER_ID = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._:-]{7,127}$")


def normalize_user_id(value: str) -> uuid.UUID:
    normalized = value.strip()
    if not _SAFE_USER_ID.fullmatch(normalized):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid X-Igris-User-Id",
        )
    try:
        return uuid.UUID(normalized)
    except ValueError:
        return uuid.uuid5(uuid.NAMESPACE_URL, f"igris-beta:{normalized}")


def resolve_user_id(
    x_igris_user_id: str | None = Header(default=None, alias="X-Igris-User-Id"),
) -> uuid.UUID:
    if x_igris_user_id:
        return normalize_user_id(x_igris_user_id)
    if settings.app_env == "production":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="X-Igris-User-Id is required",
        )
    return SYSTEM_USER_ID


def resolve_websocket_user_id(
    user_id: str | None = Query(default=None),
) -> uuid.UUID:
    if user_id:
        return normalize_user_id(user_id)
    if settings.app_env == "production":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="user_id is required",
        )
    return SYSTEM_USER_ID
