from __future__ import annotations

import asyncio
import time
import uuid

from fastapi import FastAPI, Request
from fastapi.responses import ORJSONResponse, Response

from app.api.responses import error_response
from app.core.config import settings
from app.core.logging import get_logger, request_id_var

logger = get_logger(__name__)


def register_http_middleware(app: FastAPI) -> None:
    @app.middleware("http")
    async def request_context_middleware(request: Request, call_next) -> Response:
        request_id = request.headers.get("x-request-id", str(uuid.uuid4()))
        request.state.request_id = request_id
        token = request_id_var.set(request_id)
        start = time.perf_counter()
        logger.info(
            "request_started",
            extra={
                "context": {
                    "method": request.method,
                    "path": request.url.path,
                }
            },
        )
        try:
            async with asyncio.timeout(settings.request_timeout_seconds):
                response = await call_next(request)
        except TimeoutError:
            logger.warning(
                "request_timeout",
                extra={
                    "context": {
                        "method": request.method,
                        "path": request.url.path,
                    }
                },
            )
            response = ORJSONResponse(
                status_code=504,
                content=error_response(
                    code="request_timeout",
                    message="Request timed out",
                ),
            )
        finally:
            elapsed_ms = round((time.perf_counter() - start) * 1000, 2)
            logger.info(
                "request_complete",
                extra={
                    "context": {
                        "method": request.method,
                        "path": request.url.path,
                        "status_code": getattr(locals().get("response"), "status_code", 500),
                        "duration_ms": elapsed_ms,
                    }
                },
            )
            request_id_var.reset(token)

        response.headers["x-request-id"] = request_id
        return response
