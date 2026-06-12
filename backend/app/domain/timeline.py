from __future__ import annotations

from datetime import datetime
from enum import Enum
from uuid import UUID, uuid4

from pydantic import BaseModel, Field


class TimeBlockKind(str, Enum):
    TASK = "TASK"
    BUFFER = "BUFFER"
    FREE = "FREE"


class TimeBlock(BaseModel):
    id: UUID = Field(default_factory=uuid4)
    user_id: UUID
    date: str
    start_time: datetime
    end_time: datetime
    task_id: UUID | None = None
    kind: TimeBlockKind = TimeBlockKind.TASK
    source: str = "scheduler"
    auto_generated: bool = True
    locked: bool = False


class DaySchedule(BaseModel):
    user_id: UUID
    date: str
    blocks: list[TimeBlock] = Field(default_factory=list)
    generated_at: datetime
    revision: int = 0


class TaskPlacement(BaseModel):
    task_id: UUID
    target_date: str
    target_start_time: datetime | None = None
