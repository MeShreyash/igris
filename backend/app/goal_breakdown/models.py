from __future__ import annotations

from datetime import date, datetime
from enum import Enum
from typing import Any
from uuid import UUID, uuid4

from pydantic import BaseModel, Field

from app.domain.task import EnergyLevel, TaskPriority
from app.scheduler.models import FocusRequirement


class GoalCategory(str, Enum):
    LEARNING = "LEARNING"
    HEALTH = "HEALTH"
    CAREER = "CAREER"
    FITNESS = "FITNESS"
    FINANCE = "FINANCE"
    CREATIVE = "CREATIVE"
    STARTUP = "STARTUP"
    HABIT = "HABIT"
    TRANSFORMATION = "TRANSFORMATION"
    GENERAL = "GENERAL"


class GoalComplexity(str, Enum):
    LOW = "LOW"
    MODERATE = "MODERATE"
    HIGH = "HIGH"
    AMBIGUOUS = "AMBIGUOUS"


class ExecutionStyle(str, Enum):
    STRUCTURED = "STRUCTURED"
    REPETITIVE = "REPETITIVE"
    EXPLORATORY = "EXPLORATORY"
    PROJECT_BASED = "PROJECT_BASED"
    IDENTITY_BASED = "IDENTITY_BASED"


class GoalSignal(str, Enum):
    QUICK_WIN = "QUICK_WIN"
    FOUNDATION = "FOUNDATION"
    DEPTH = "DEPTH"
    CONSISTENCY = "CONSISTENCY"
    RECOVERY = "RECOVERY"


class DependencyStrength(str, Enum):
    HARD = "HARD"
    SOFT = "SOFT"


class PlanningMetadata(BaseModel):
    target_date: date | None = None
    weekly_availability_hours: float = 6.0
    difficulty_level: float = Field(default=0.5, ge=0.0, le=1.0)
    preferred_intensity: float = Field(default=0.5, ge=0.0, le=1.0)
    user_habits: list[str] = Field(default_factory=list)
    completion_history: list[bool] = Field(default_factory=list)
    current_skill_level: float = Field(default=0.3, ge=0.0, le=1.0)
    schedule_constraints: list[str] = Field(default_factory=list)
    burnout_risk: float = Field(default=0.2, ge=0.0, le=1.0)
    focus_patterns: list[str] = Field(default_factory=list)
    energy_patterns: list[str] = Field(default_factory=list)
    long_term_goals: list[str] = Field(default_factory=list)
    motivation_profile: dict[str, float] = Field(default_factory=dict)


class GoalInput(BaseModel):
    id: UUID = Field(default_factory=uuid4)
    user_id: UUID
    title: str
    description: str | None = None
    metadata: PlanningMetadata = Field(default_factory=PlanningMetadata)
    created_at: datetime = Field(default_factory=datetime.utcnow)


class GoalBlueprint(BaseModel):
    category: GoalCategory
    complexity: GoalComplexity
    estimated_horizon_weeks: int
    execution_style: ExecutionStyle
    required_consistency: float
    cognitive_intensity: float
    uncertainty_level: float
    major_domains: list[str]
    suggested_goal_importance: float


class DependencyLink(BaseModel):
    depends_on: UUID
    strength: DependencyStrength = DependencyStrength.HARD
    reason: str


class Objective(BaseModel):
    id: UUID = Field(default_factory=uuid4)
    title: str
    description: str
    measurable_outcome: str
    priority: int = Field(ge=1, le=5)
    phase_order: int = 0
    dependencies: list[DependencyLink] = Field(default_factory=list)
    confidence_weight: float = 0.5


class Milestone(BaseModel):
    id: UUID = Field(default_factory=uuid4)
    objective_id: UUID
    title: str
    description: str
    target_week: int
    psychological_value: float = Field(default=0.5, ge=0.0, le=1.0)
    compression_safe: bool = True
    success_criteria: list[str] = Field(default_factory=list)


class ExecutionPhase(BaseModel):
    id: UUID = Field(default_factory=uuid4)
    title: str
    phase_order: int
    focus: str
    objectives: list[UUID] = Field(default_factory=list)


class ActionTask(BaseModel):
    id: UUID = Field(default_factory=uuid4)
    milestone_id: UUID
    objective_id: UUID
    title: str
    description: str
    estimated_duration: int = Field(gt=0)
    priority: TaskPriority
    energy_requirement: EnergyLevel
    focus_requirement: FocusRequirement
    execution_confidence: float = Field(default=0.5, ge=0.0, le=1.0)
    urgency_level: float = Field(default=0.3, ge=0.0, le=1.0)
    goal_importance: float = Field(default=0.5, ge=0.0, le=1.0)
    context_key: str | None = None
    tags: list[str] = Field(default_factory=list)
    dependencies: list[UUID] = Field(default_factory=list)
    quick_win: bool = False
    progressive_stage: int = 1


class DailyActionUnit(BaseModel):
    id: UUID = Field(default_factory=uuid4)
    title: str
    task_ids: list[UUID]
    estimated_total_minutes: int
    difficulty_band: int = 1
    psychological_load: float = 0.0


class UserPlanningProfile(BaseModel):
    user_id: UUID
    sustainable_weekly_hours: float
    max_daily_focus_minutes: int
    preferred_session_minutes: int
    burnout_risk: float
    consistency_score: float
    momentum_score: float
    avoidance_pattern_score: float = 0.0


class GoalPlan(BaseModel):
    goal: GoalInput
    blueprint: GoalBlueprint
    phases: list[ExecutionPhase]
    objectives: list[Objective]
    milestones: list[Milestone]
    tasks: list[ActionTask]
    daily_units: list[DailyActionUnit]
    planning_profile: UserPlanningProfile
    adaptation_notes: list[str] = Field(default_factory=list)
    metadata: dict[str, Any] = Field(default_factory=dict)
