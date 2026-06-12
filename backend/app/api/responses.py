from __future__ import annotations

from collections.abc import Mapping
from typing import Any

from app.core.logging import request_id_var


def success_response(
    data: Mapping[str, Any] | list[Any] | str | int | float | bool | None,
    *,
    meta: Mapping[str, Any] | None = None,
) -> dict[str, Any]:
    return {
        "success": True,
        "data": data,
        "meta": {
            "request_id": request_id_var.get(),
            **(dict(meta) if meta else {}),
        },
    }


def error_response(
    *,
    code: str,
    message: str,
    details: Any = None,
    meta: Mapping[str, Any] | None = None,
) -> dict[str, Any]:
    return {
        "success": False,
        "error": {
            "code": code,
            "message": message,
            "details": details,
        },
        "meta": {
            "request_id": request_id_var.get(),
            **(dict(meta) if meta else {}),
        },
    }
