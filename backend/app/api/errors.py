from __future__ import annotations

from fastapi import FastAPI, HTTPException, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import ORJSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

from app.api.responses import error_response
from app.core.exceptions import AppError
from app.core.logging import get_logger, request_id_var

logger = get_logger(__name__)


def _error_response(request: Request, *, status_code: int, **payload) -> ORJSONResponse:
    request_id = getattr(request.state, "request_id", request_id_var.get())
    response = ORJSONResponse(
        status_code=status_code,
        content=error_response(meta={"request_id": request_id}, **payload),
    )
    response.headers["x-request-id"] = request_id
    return response


def register_exception_handlers(app: FastAPI) -> None:
    @app.exception_handler(AppError)
    async def handle_app_error(request: Request, exc: AppError) -> ORJSONResponse:
        logger.warning(
            "application_error",
            extra={"context": {"error_code": exc.code, "details": exc.details}},
        )
        return _error_response(
            request,
            status_code=exc.status_code,
            code=exc.code,
            message=exc.message,
            details=exc.details,
        )

    @app.exception_handler(RequestValidationError)
    async def handle_validation_error(request: Request, exc: RequestValidationError) -> ORJSONResponse:
        return _error_response(
            request,
            status_code=422,
            code="validation_error",
            message="Request validation failed",
            details=exc.errors(),
        )

    async def handle_http_error(
        request: Request,
        exc: HTTPException | StarletteHTTPException,
    ) -> ORJSONResponse:
        return _error_response(
            request,
            status_code=exc.status_code,
            code="http_error",
            message=str(exc.detail),
            details={"status_code": exc.status_code},
        )

    app.add_exception_handler(HTTPException, handle_http_error)
    app.add_exception_handler(StarletteHTTPException, handle_http_error)

    @app.exception_handler(Exception)
    async def handle_unexpected_error(request: Request, exc: Exception) -> ORJSONResponse:
        logger.exception("unhandled_exception")
        return _error_response(
            request,
            status_code=500,
            code="internal_server_error",
            message="An unexpected error occurred",
        )
