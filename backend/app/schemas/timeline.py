from __future__ import annotations

from datetime import date, datetime
from uuid import UUID

from pydantic import BaseModel

from app.models.enums import TimeBlockKind


class TimeBlockRead(BaseModel):
    id: UUID
    task_id: UUID | None
    start_time: datetime
    end_time: datetime
    kind: TimeBlockKind
    auto_generated: bool
    locked: bool


class DayScheduleRead(BaseModel):
    date: date
    blocks: list[TimeBlockRead]


class TimelineEvent(BaseModel):
    type: str
    schedule: DayScheduleRead
