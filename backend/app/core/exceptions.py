from __future__ import annotations

from fastapi import status


class AppError(Exception):
    def __init__(
        self,
        *,
        code: str,
        message: str,
        status_code: int = status.HTTP_500_INTERNAL_SERVER_ERROR,
        details: dict[str, object] | None = None,
    ) -> None:
        super().__init__(message)
        self.code = code
        self.message = message
        self.status_code = status_code
        self.details = details or {}


class ServiceUnavailableError(AppError):
    def __init__(self, message: str, *, details: dict[str, object] | None = None) -> None:
        super().__init__(
            code="service_unavailable",
            message=message,
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            details=details,
        )


class SchedulingBusyError(AppError):
    def __init__(self, *, details: dict[str, object] | None = None) -> None:
        super().__init__(
            code="scheduler_busy",
            message="Scheduling is already in progress",
            status_code=status.HTTP_409_CONFLICT,
            details=details,
        )
