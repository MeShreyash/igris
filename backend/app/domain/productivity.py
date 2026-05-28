from __future__ import annotations

from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, Field

from app.domain.task import ProgressState


class TaskAnalytics(BaseModel):
    task_id: UUID
    planned_duration: int
    actual_duration: int
    completion_rate: float
    buffer_usage_percent: float
    delay_frequency: int
    progress_state: ProgressState


class DailyProductivitySnapshot(BaseModel):
    user_id: UUID
    date: str
    completed_tasks: int = 0
    productive_minutes: int = 0
    skipped_tasks: int = 0
    focus_minutes: int = 0
    created_at: datetime = Field(default_factory=datetime.utcnow)
