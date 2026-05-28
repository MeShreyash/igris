from __future__ import annotations

from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict


class PomodoroSessionRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    task_id: UUID
    start_time: datetime
    end_time: datetime | None
    duration: int
    is_break: bool


class PomodoroStartRequest(BaseModel):
    is_break: bool = False


class PomodoroStopRequest(BaseModel):
    ended_at: datetime | None = None
