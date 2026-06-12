from __future__ import annotations

from pydantic import BaseModel, Field

from app.goal_breakdown.models import ActionTask, GoalPlan, Milestone, Objective, PlanningMetadata
from app.schemas.goal import GoalRead
from app.schemas.task import TaskRead


class GoalBreakdownRequest(BaseModel):
    description: str | None = Field(default=None, max_length=4000)
    metadata: PlanningMetadata = Field(default_factory=PlanningMetadata)


class GoalMaterializeRequest(GoalBreakdownRequest):
    limit: int | None = Field(default=None, ge=1, le=200)


class GoalBreakdownResponse(BaseModel):
    goal: GoalRead
    plan: GoalPlan
    objectives: list[Objective]
    milestones: list[Milestone]
    suggested_tasks: list[ActionTask]


class GoalMaterializeResponse(BaseModel):
    goal: GoalRead
    plan: GoalPlan
    objectives: list[Objective]
    milestones: list[Milestone]
    suggested_tasks: list[ActionTask]
    created_tasks: list[TaskRead]
