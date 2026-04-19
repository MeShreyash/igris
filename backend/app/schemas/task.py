from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class TaskCreate(BaseModel):
    title: str = Field(min_length=1, max_length=255)
    duration: int = Field(gt=0, le=1440)
    actual_time_spent: int = Field(default=0, ge=0)
    priority: int = Field(default=3, ge=1, le=5)
    goal_id: str
    status: str = Field(default="pending", pattern="^(pending|completed|skipped)$")
    scheduled_time: datetime | None = None
    notification_enabled: bool = True
    alarm_enabled: bool = False


class TaskUpdate(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=255)
    duration: int | None = Field(default=None, gt=0, le=1440)
    actual_time_spent: int | None = Field(default=None, ge=0)
    priority: int | None = Field(default=None, ge=1, le=5)
    goal_id: str | None = None
    status: str | None = Field(default=None, pattern="^(pending|completed|skipped)$")
    scheduled_time: datetime | None = None
    notification_enabled: bool | None = None
    alarm_enabled: bool | None = None


class TaskRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    title: str
    duration: int
    actual_time_spent: int
    priority: int
    goal_id: str
    status: str
    scheduled_time: datetime | None
    created_at: datetime
    completed_at: datetime | None
    notification_enabled: bool
    alarm_enabled: bool


class TaskActionResponse(BaseModel):
    message: str
    task: TaskRead
