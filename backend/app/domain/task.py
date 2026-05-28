from __future__ import annotations

from datetime import datetime
from enum import Enum, IntEnum
from typing import Any
from uuid import UUID, uuid4

from pydantic import BaseModel, Field


class TaskPriority(IntEnum):
    VERY_HIGH = 1
    HIGH = 2
    MEDIUM = 3
    LOW = 4


class EnergyLevel(str, Enum):
    HIGH = "HIGH"
    MEDIUM = "MEDIUM"
    LOW = "LOW"


class TaskStatus(str, Enum):
    PENDING = "PENDING"
    IN_PROGRESS = "IN_PROGRESS"
    COMPLETED = "COMPLETED"
    SKIPPED = "SKIPPED"


class ProgressState(str, Enum):
    GREEN = "GREEN"
    YELLOW = "YELLOW"
    RED = "RED"


class Task(BaseModel):
    id: UUID = Field(default_factory=uuid4)
    user_id: UUID
    title: str
    duration: int = Field(gt=0)
    priority: TaskPriority
    deadline: datetime | None = None
    created_at: datetime
    updated_at: datetime
    energy_level: EnergyLevel = EnergyLevel.MEDIUM
    is_fixed: bool = False
    can_split: bool = False
    buffer_time: int = Field(default=15, ge=0)
    status: TaskStatus = TaskStatus.PENDING
    goal_id: UUID | None = None
    time_spent: int = Field(default=0, ge=0)
    scheduled_date: str | None = None
    scheduled_start: datetime | None = None
    scheduled_end: datetime | None = None
    stack_rank: float = 0.0
    metadata: dict[str, Any] = Field(default_factory=dict)
