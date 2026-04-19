from __future__ import annotations

from datetime import date

from pydantic import BaseModel

from app.schemas.task import TaskRead


class ScheduleResponse(BaseModel):
    date: date
    tasks: list[TaskRead]
    total_tasks: int
    total_duration: int
