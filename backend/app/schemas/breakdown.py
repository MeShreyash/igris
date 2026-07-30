from __future__ import annotations

from datetime import date
from uuid import UUID

from pydantic import BaseModel, Field

from app.schemas.task import TaskRead


class GoalBreakdownOptions(BaseModel):
    """User-tunable planning inputs for the goal breakdown engine.

    All fields are optional; sensible defaults mirror PlanningMetadata so a
    caller can request a breakdown with just the goal id.
    """

    weekly_availability_hours: float = Field(default=6.0, ge=1.0, le=80.0)
    target_date: date | None = None
    preferred_intensity: float = Field(default=0.5, ge=0.0, le=1.0)
    current_skill_level: float = Field(default=0.3, ge=0.0, le=1.0)
    burnout_risk: float = Field(default=0.2, ge=0.0, le=1.0)


class BlueprintOut(BaseModel):
    category: str
    complexity: str
    execution_style: str
    estimated_horizon_weeks: int
    required_consistency: float
    cognitive_intensity: float


class ObjectiveOut(BaseModel):
    id: UUID
    title: str
    description: str
    measurable_outcome: str
    priority: int
    phase_order: int


class MilestoneOut(BaseModel):
    id: UUID
    objective_id: UUID
    title: str
    target_week: int
    success_criteria: list[str]


class ActionTaskOut(BaseModel):
    id: UUID
    objective_id: UUID
    milestone_id: UUID
    title: str
    description: str
    estimated_duration: int
    priority: int
    energy_requirement: str
    focus_requirement: str
    quick_win: bool
    progressive_stage: int


class DailyUnitOut(BaseModel):
    title: str
    estimated_total_minutes: int
    difficulty_band: int
    psychological_load: float
    task_count: int


class GoalBreakdownPlan(BaseModel):
    goal_id: UUID
    goal_name: str
    blueprint: BlueprintOut
    objectives: list[ObjectiveOut]
    milestones: list[MilestoneOut]
    tasks: list[ActionTaskOut]
    daily_units: list[DailyUnitOut]
    adaptation_notes: list[str]
    task_count: int
    objective_count: int
    milestone_count: int


class GoalBreakdownApplyResult(BaseModel):
    message: str
    created_count: int
    tasks: list[TaskRead]
