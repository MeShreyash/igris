from __future__ import annotations

from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

from app.models.enums import EnergyLevel, ProgressState, TaskPriority, TaskStatus


class TaskBase(BaseModel):
    title: str = Field(min_length=1, max_length=255)
    duration: int = Field(gt=0, le=1440)
    priority: TaskPriority
    deadline: datetime | None = None
    energy_level: EnergyLevel = EnergyLevel.MEDIUM
    is_fixed: bool = False
    can_split: bool = False
    buffer_time: int = Field(default=15, ge=0, le=180)
    status: TaskStatus = TaskStatus.PENDING
    goal_id: UUID | None = None
    notes: str | None = None
    alarm_enabled: bool = False


class TaskCreate(TaskBase):
    pass


class TaskUpdate(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=255)
    duration: int | None = Field(default=None, gt=0, le=1440)
    priority: TaskPriority | None = None
    deadline: datetime | None = None
    energy_level: EnergyLevel | None = None
    is_fixed: bool | None = None
    can_split: bool | None = None
    buffer_time: int | None = Field(default=None, ge=0, le=180)
    status: TaskStatus | None = None
    goal_id: UUID | None = None
    notes: str | None = None
    alarm_enabled: bool | None = None
    today_order: int | None = None
    queue_order: int | None = None


class TaskMetrics(BaseModel):
    score: float
    urgency_score: float
    deadline_score: float
    time_spent: int
    progress_state: ProgressState
    buffer_mode: bool
    overflow: bool


class TaskRead(TaskBase, TaskMetrics):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    created_at: datetime
    updated_at: datetime
    completed_at: datetime | None
    reschedule_count: int
    today_order: int | None
    queue_order: int | None


class TaskAnalytics(BaseModel):
    task_id: UUID
    planned_duration: int
    actual_time_spent: int
    completion_rate: float
    overdue: bool
    buffer_usage_percent: float
    delay_frequency: int


class TaskActionResponse(BaseModel):
    message: str
    task: TaskRead


class TaskOrderPatch(BaseModel):
    id: UUID
    today_order: int | None = None
    queue_order: int | None = None


class TaskReorderRequest(BaseModel):
    tasks: list[TaskOrderPatch]
