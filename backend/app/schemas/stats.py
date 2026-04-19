from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel, Field


class MvpTaskInput(BaseModel):
    id: str
    title: str
    duration: int = Field(gt=0)
    actual_time_spent: int = Field(default=0, ge=0)
    priority: int = Field(ge=1, le=5)
    goal_id: str
    status: str = Field(pattern="^(pending|completed|skipped)$")
    created_at: datetime
    completed_at: datetime | None = None
    is_deep_work: bool = False


class MvpGoalInput(BaseModel):
    id: str
    name: str
    priority: int = Field(ge=1, le=5)


class MvpStatsRequest(BaseModel):
    tasks: list[MvpTaskInput] | None = None
    goals: list[MvpGoalInput] | None = None


class MvpSummary(BaseModel):
    productivity_score: int
    weekly_change: str


class MvpExecution(BaseModel):
    tasks_completed: int
    tasks_planned: int
    completion_rate: float
    total_productive_minutes: int
    streak: int
    spillover_rate: float


class MvpQuality(BaseModel):
    focus_time: int
    efficiency_score: float


class GoalAlignmentItem(BaseModel):
    goal_id: str
    goal_name: str
    percent: float


class MvpStrategy(BaseModel):
    high_value_work_ratio: float
    goal_alignment: list[GoalAlignmentItem]


class MvpProgress(BaseModel):
    tasks_completed_diff: int
    focus_time_diff: int
    efficiency_diff: float
    this_week_completed: int
    last_week_completed: int


class MvpTrendPoint(BaseModel):
    label: str
    value: float


class MvpStatsResponse(BaseModel):
    summary: MvpSummary
    execution: MvpExecution
    quality: MvpQuality
    strategy: MvpStrategy
    progress: MvpProgress
    insights: list[str]
    trend: list[MvpTrendPoint]
