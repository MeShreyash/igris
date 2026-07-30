from __future__ import annotations

import uuid
from uuid import UUID

from app.goal_breakdown.models import GoalInput, GoalPlan, PlanningMetadata
from app.goal_breakdown.orchestrator import GoalBreakdownOrchestrator
from app.models.enums import EnergyLevel, TaskPriority, TaskStatus
from app.schemas.breakdown import (
    ActionTaskOut,
    BlueprintOut,
    DailyUnitOut,
    GoalBreakdownApplyResult,
    GoalBreakdownOptions,
    GoalBreakdownPlan,
    MilestoneOut,
    ObjectiveOut,
)
from app.schemas.task import TaskCreate
from app.services.goal_service import GoalService
from app.services.task_service import TaskService

# Single-user MVP: goals have no user_id column, so we derive a stable synthetic
# id for the planning engine (which requires one on GoalInput).
_LOCAL_USER_ID = uuid.uuid5(uuid.NAMESPACE_DNS, "igris-local-user")


class GoalBreakdownService:
    def __init__(
        self,
        orchestrator: GoalBreakdownOrchestrator,
        goal_service: GoalService,
        task_service: TaskService,
    ) -> None:
        self.orchestrator = orchestrator
        self.goal_service = goal_service
        self.task_service = task_service

    async def preview(self, goal_id: UUID, options: GoalBreakdownOptions) -> GoalBreakdownPlan:
        goal = await self.goal_service.get_goal(goal_id)
        plan = self.orchestrator.build_plan(self._to_goal_input(goal, options))
        return self._serialize_plan(goal_id, goal.name, plan)

    async def apply(self, goal_id: UUID, options: GoalBreakdownOptions) -> GoalBreakdownApplyResult:
        goal = await self.goal_service.get_goal(goal_id)
        plan = self.orchestrator.build_plan(self._to_goal_input(goal, options))

        created = []
        for action in plan.tasks:
            payload = TaskCreate(
                title=action.title,
                duration=max(action.estimated_duration, 5),
                priority=TaskPriority(int(action.priority)),
                deadline=None,
                energy_level=EnergyLevel(action.energy_requirement.value),
                is_fixed=False,
                can_split=action.focus_requirement.value != "LIGHT",
                buffer_time=15,
                status=TaskStatus.PENDING,
                goal_id=goal.id,
                notes=action.description,
                alarm_enabled=False,
            )
            created.append(await self.task_service.create_task(payload))

        tasks = [await self.task_service.serialize_task(task) for task in created]
        return GoalBreakdownApplyResult(
            message=f"Added {len(tasks)} task{'s' if len(tasks) != 1 else ''} from your goal breakdown.",
            created_count=len(tasks),
            tasks=tasks,
        )

    def _to_goal_input(self, goal, options: GoalBreakdownOptions) -> GoalInput:
        return GoalInput(
            user_id=_LOCAL_USER_ID,
            title=goal.name,
            description=None,
            metadata=PlanningMetadata(
                target_date=options.target_date,
                weekly_availability_hours=options.weekly_availability_hours,
                preferred_intensity=options.preferred_intensity,
                current_skill_level=options.current_skill_level,
                burnout_risk=options.burnout_risk,
            ),
        )

    def _serialize_plan(self, goal_id: UUID, goal_name: str, plan: GoalPlan) -> GoalBreakdownPlan:
        return GoalBreakdownPlan(
            goal_id=goal_id,
            goal_name=goal_name,
            blueprint=BlueprintOut(
                category=plan.blueprint.category.value,
                complexity=plan.blueprint.complexity.value,
                execution_style=plan.blueprint.execution_style.value,
                estimated_horizon_weeks=plan.blueprint.estimated_horizon_weeks,
                required_consistency=round(plan.blueprint.required_consistency, 2),
                cognitive_intensity=round(plan.blueprint.cognitive_intensity, 2),
            ),
            objectives=[
                ObjectiveOut(
                    id=objective.id,
                    title=objective.title,
                    description=objective.description,
                    measurable_outcome=objective.measurable_outcome,
                    priority=objective.priority,
                    phase_order=objective.phase_order,
                )
                for objective in plan.objectives
            ],
            milestones=[
                MilestoneOut(
                    id=milestone.id,
                    objective_id=milestone.objective_id,
                    title=milestone.title,
                    target_week=milestone.target_week,
                    success_criteria=milestone.success_criteria,
                )
                for milestone in plan.milestones
            ],
            tasks=[
                ActionTaskOut(
                    id=task.id,
                    objective_id=task.objective_id,
                    milestone_id=task.milestone_id,
                    title=task.title,
                    description=task.description,
                    estimated_duration=task.estimated_duration,
                    priority=int(task.priority),
                    energy_requirement=task.energy_requirement.value,
                    focus_requirement=task.focus_requirement.value,
                    quick_win=task.quick_win,
                    progressive_stage=task.progressive_stage,
                )
                for task in plan.tasks
            ],
            daily_units=[
                DailyUnitOut(
                    title=unit.title,
                    estimated_total_minutes=unit.estimated_total_minutes,
                    difficulty_band=unit.difficulty_band,
                    psychological_load=unit.psychological_load,
                    task_count=len(unit.task_ids),
                )
                for unit in plan.daily_units
            ],
            adaptation_notes=plan.adaptation_notes,
            task_count=len(plan.tasks),
            objective_count=len(plan.objectives),
            milestone_count=len(plan.milestones),
        )
