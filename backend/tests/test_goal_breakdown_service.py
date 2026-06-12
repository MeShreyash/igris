from __future__ import annotations

import asyncio
from datetime import datetime, timezone
from uuid import uuid4

from app.goal_breakdown.models import (
    ActionTask,
    DailyActionUnit,
    ExecutionStyle,
    ExecutionPhase,
    GoalBlueprint,
    GoalCategory,
    GoalComplexity,
    GoalInput,
    GoalPlan,
    Milestone,
    Objective,
    PlanningMetadata,
    UserPlanningProfile,
)
from app.goal_breakdown.orchestrator import GoalBreakdownOrchestrator
from app.models.enums import EnergyLevel, ProgressState, TaskPriority
from app.models.goal import Goal
from app.scheduler.models import FocusRequirement
from app.schemas.task import TaskCreate, TaskRead
from app.services.goal_breakdown_service import GoalBreakdownService


class StubGoalService:
    def __init__(self, goal: Goal) -> None:
        self.goal = goal

    async def get_goal(self, goal_id):
        assert goal_id == self.goal.id
        return self.goal


class StubTaskService:
    def __init__(self) -> None:
        self.payloads: list[TaskCreate] = []
        self.existing_tasks: list[TaskCreate] = []

    async def list_tasks(self):
        return self.existing_tasks

    async def create_task(self, payload: TaskCreate):
        self.payloads.append(payload)
        self.existing_tasks.append(payload)
        return payload

    async def serialize_task(self, task: TaskCreate) -> TaskRead:
        now = datetime.now(timezone.utc)
        return TaskRead(
            id=uuid4(),
            created_at=now,
            updated_at=now,
            completed_at=None,
            reschedule_count=0,
            today_order=None,
            queue_order=len(self.payloads),
            score=0.0,
            urgency_score=0.0,
            deadline_score=0.0,
            time_spent=0,
            progress_state=ProgressState.GREEN,
            buffer_mode=False,
            overflow=False,
            **task.model_dump(),
        )


class StubOrchestrator(GoalBreakdownOrchestrator):
    def __init__(self, plan: GoalPlan) -> None:
        self._plan = plan

    def build_plan(self, goal: GoalInput) -> GoalPlan:  # type: ignore[override]
        assert goal.title
        return self._plan


def _build_plan(goal_id) -> GoalPlan:
    metadata = PlanningMetadata()
    goal_input = GoalInput(
        id=goal_id,
        user_id=uuid4(),
        title="Learn Flutter",
        description="Ship a real app",
        metadata=metadata,
        created_at=datetime.now(timezone.utc),
    )
    objective = Objective(
        title="Build foundations",
        description="Learn the core workflow",
        measurable_outcome="Complete first module",
        priority=2,
    )
    milestone = Milestone(
        objective_id=objective.id,
        title="Week 1 basics",
        description="Cover setup and widgets",
        target_week=1,
    )
    action_tasks = [
        ActionTask(
            milestone_id=milestone.id,
            objective_id=objective.id,
            title="Study widget tree for 30 minutes",
            description="Understand widget composition",
            estimated_duration=30,
            priority=TaskPriority.HIGH,
            energy_requirement=EnergyLevel.MEDIUM,
            focus_requirement=FocusRequirement.MODERATE,
            execution_confidence=0.82,
            quick_win=True,
        ),
        ActionTask(
            milestone_id=milestone.id,
            objective_id=objective.id,
            title="Build a tiny counter app",
            description="Practice state updates",
            estimated_duration=45,
            priority=TaskPriority.MEDIUM,
            energy_requirement=EnergyLevel.HIGH,
            focus_requirement=FocusRequirement.DEEP,
            execution_confidence=0.63,
        ),
    ]
    return GoalPlan(
        goal=goal_input,
        blueprint=GoalBlueprint(
            category=GoalCategory.LEARNING,
            complexity=GoalComplexity.MODERATE,
            estimated_horizon_weeks=6,
            execution_style=ExecutionStyle.STRUCTURED,
            required_consistency=0.7,
            cognitive_intensity=0.6,
            uncertainty_level=0.2,
            major_domains=["practice"],
            suggested_goal_importance=0.7,
        ),
        phases=[ExecutionPhase(title="Foundation", phase_order=1, focus="Basics")],
        objectives=[objective],
        milestones=[milestone],
        tasks=action_tasks,
        daily_units=[
            DailyActionUnit(
                title="Day 1",
                task_ids=[action_tasks[0].id],
                estimated_total_minutes=30,
            )
        ],
        planning_profile=UserPlanningProfile(
            user_id=uuid4(),
            sustainable_weekly_hours=6.0,
            max_daily_focus_minutes=120,
            preferred_session_minutes=45,
            burnout_risk=0.2,
            consistency_score=0.6,
            momentum_score=0.6,
        ),
    )


def test_materialize_tasks_honors_limit_and_maps_notes() -> None:
    goal = Goal(
        id=uuid4(),
        name="Learn Flutter",
        priority=2,
    )
    plan = _build_plan(goal.id)
    task_service = StubTaskService()
    service = GoalBreakdownService(
        goal_service=StubGoalService(goal),
        task_service=task_service,
        orchestrator=StubOrchestrator(plan),
    )

    _, _, created = asyncio.run(service.materialize_tasks(goal.id, limit=1))

    assert len(created) == 1
    assert len(task_service.payloads) == 1
    assert task_service.payloads[0].goal_id == goal.id
    assert "[Goal Breakdown]" in (task_service.payloads[0].notes or "")


def test_materialize_tasks_keeps_tasks_in_queue_and_skips_duplicates() -> None:
    goal = Goal(
        id=uuid4(),
        name="Learn Flutter",
        priority=2,
    )
    plan = _build_plan(goal.id)
    task_service = StubTaskService()
    service = GoalBreakdownService(
        goal_service=StubGoalService(goal),
        task_service=task_service,
        orchestrator=StubOrchestrator(plan),
    )

    _, _, first_created = asyncio.run(service.materialize_tasks(goal.id))
    _, _, second_created = asyncio.run(service.materialize_tasks(goal.id))

    assert len(first_created) == len(plan.tasks)
    assert second_created == []
    assert all(task.goal_id == goal.id for task in task_service.payloads)
    assert all(task.status.name == "PENDING" for task in task_service.payloads)
    assert all(task.today_order is None for task in first_created)
    assert all(task.queue_order is not None for task in first_created)
