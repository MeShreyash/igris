from __future__ import annotations

from datetime import date, datetime, time
from enum import Enum
from typing import Any
from uuid import UUID, uuid4

from pydantic import BaseModel, Field

from app.domain.task import EnergyLevel, TaskPriority, TaskStatus


class FocusRequirement(str, Enum):
    DEEP = "DEEP"
    MODERATE = "MODERATE"
    LIGHT = "LIGHT"


class ProductivityZone(str, Enum):
    PEAK = "PEAK"
    STEADY = "STEADY"
    RECOVERY = "RECOVERY"


class OverflowType(str, Enum):
    CRITICAL = "CRITICAL"
    FLEXIBLE = "FLEXIBLE"
    BACKLOG = "BACKLOG"


class RecoveryMode(str, Enum):
    NORMAL = "NORMAL"
    LIGHT = "LIGHT"
    RECOVERY = "RECOVERY"


class ConstraintStrength(str, Enum):
    HARD = "HARD"
    SOFT = "SOFT"


class PreferredTimeWindow(BaseModel):
    start: time
    end: time
    strength: ConstraintStrength = ConstraintStrength.SOFT


class SchedulingMetadata(BaseModel):
    goal_importance: float = 0.5
    completion_confidence: float = 0.5
    consistency_boost: float = 0.0
    fatigue_cost: float = 0.0
    context_key: str | None = None
    last_completed_at: datetime | None = None
    skip_count: int = 0
    procrastination_score: float = 0.0
    historical_accuracy: float = 1.0
    source: str = "manual"


class AdaptiveTask(BaseModel):
    id: UUID = Field(default_factory=uuid4)
    title: str
    description: str | None = None
    estimated_duration: int = Field(gt=0)
    priority: TaskPriority
    deadline: datetime | None = None
    status: TaskStatus = TaskStatus.PENDING
    energy_level_required: EnergyLevel = EnergyLevel.MEDIUM
    focus_requirement: FocusRequirement = FocusRequirement.MODERATE
    preferred_time_window: PreferredTimeWindow | None = None
    goal_linkage: str | None = None
    completion_history: list[bool] = Field(default_factory=list)
    tags: list[str] = Field(default_factory=list)
    dependencies: list[UUID] = Field(default_factory=list)
    created_at: datetime
    updated_at: datetime
    can_split: bool = False
    minimum_split_minutes: int = Field(default=30, ge=15)
    buffer_minutes: int = Field(default=15, ge=0)
    scheduling_metadata: SchedulingMetadata = Field(default_factory=SchedulingMetadata)


class FixedEvent(BaseModel):
    id: UUID = Field(default_factory=uuid4)
    title: str
    start_time: datetime
    end_time: datetime
    energy_cost: float = 0.0


class FreeWindow(BaseModel):
    start_time: datetime
    end_time: datetime
    zone: ProductivityZone
    fragmentation_index: float = 0.0

    @property
    def duration_minutes(self) -> int:
        return max(int((self.end_time - self.start_time).total_seconds() // 60), 0)


class UserEnergyPattern(BaseModel):
    peak_start: time = time(8, 0)
    peak_end: time = time(12, 0)
    steady_start: time = time(13, 0)
    steady_end: time = time(17, 0)
    recovery_start: time = time(18, 0)
    recovery_end: time = time(21, 0)


class UserProductivityProfile(BaseModel):
    user_id: UUID
    energy_pattern: UserEnergyPattern = Field(default_factory=UserEnergyPattern)
    average_daily_completion_rate: float = 0.6
    deep_work_tolerance_minutes: int = 180
    max_focus_blocks_per_day: int = 3
    preferred_context_clusters: list[str] = Field(default_factory=list)
    interruption_sensitivity: float = 0.5
    recovery_mode: RecoveryMode = RecoveryMode.NORMAL


class RecoveryState(BaseModel):
    mode: RecoveryMode = RecoveryMode.NORMAL
    reason: str | None = None
    density_multiplier: float = 1.0
    easy_win_bias: float = 0.0
    deep_work_cap_minutes: int | None = None


class PlacementScore(BaseModel):
    total: float
    priority_component: float
    urgency_component: float
    execution_probability_component: float
    energy_alignment_component: float
    focus_alignment_component: float
    goal_importance_component: float
    consistency_component: float
    fatigue_component: float
    context_switch_penalty: float


class PlacementCandidate(BaseModel):
    task: AdaptiveTask
    window: FreeWindow
    score: PlacementScore
    start_time: datetime
    end_time: datetime
    split_minutes: int | None = None


class ScheduledBlock(BaseModel):
    id: UUID = Field(default_factory=uuid4)
    task_id: UUID | None = None
    title: str
    start_time: datetime
    end_time: datetime
    zone: ProductivityZone
    block_type: str
    tags: list[str] = Field(default_factory=list)
    metadata: dict[str, Any] = Field(default_factory=dict)


class OverflowItem(BaseModel):
    task: AdaptiveTask
    overflow_type: OverflowType
    reason: str
    recommended_date: date | None = None


class TimelineResult(BaseModel):
    date: date
    scheduled_blocks: list[ScheduledBlock] = Field(default_factory=list)
    overflow_items: list[OverflowItem] = Field(default_factory=list)
    workload_minutes: int = 0
    focus_minutes: int = 0
    confidence_score: float = 0.0
    recovery_state: RecoveryState = Field(default_factory=RecoveryState)


class RescheduleTrigger(str, Enum):
    TASK_ADDED = "TASK_ADDED"
    TASK_REMOVED = "TASK_REMOVED"
    TASK_SKIPPED = "TASK_SKIPPED"
    TASK_DELAYED = "TASK_DELAYED"
    DURATION_OVERRUN = "DURATION_OVERRUN"
    CALENDAR_CHANGE = "CALENDAR_CHANGE"
    DAY_REFRESH = "DAY_REFRESH"


class RescheduleRequest(BaseModel):
    trigger: RescheduleTrigger
    date: date
    affected_task_ids: list[UUID] = Field(default_factory=list)
    preserve_block_ids: list[UUID] = Field(default_factory=list)
    reason: str | None = None


class SchedulingContext(BaseModel):
    tasks: list[AdaptiveTask]
    fixed_events: list[FixedEvent] = Field(default_factory=list)
    profile: UserProductivityProfile
    recovery_state: RecoveryState = Field(default_factory=RecoveryState)
    now: datetime
