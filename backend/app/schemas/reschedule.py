from __future__ import annotations

from datetime import date

from pydantic import BaseModel, Field

from app.schemas.timeline import DayScheduleRead


class RescheduleRequest(BaseModel):
    target_date: date | None = None
    horizon_days: int = Field(default=3, ge=1, le=14)


class RescheduleResponse(BaseModel):
    message: str
    schedules: list[DayScheduleRead]
