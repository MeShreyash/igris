from __future__ import annotations

from datetime import datetime, time, timezone
from uuid import UUID

from app.goal_breakdown.models import ActionTask, GoalInput, GoalPlan, PlanningMetadata
from app.goal_breakdown.orchestrator import GoalBreakdownOrchestrator
from app.models.enums import EnergyLevel, TaskPriority
from app.models.goal import Goal
from app.schemas.task import TaskCreate, TaskRead
from app.services.goal_service import GoalService
from app.services.task_service import TaskService

SYSTEM_USER_ID = UUID("00000000-0000-0000-0000-000000000001")


class GoalBreakdownService:
    def __init__(
        self,
        goal_service: GoalService,
        task_service: TaskService,
        orchestrator: GoalBreakdownOrchestrator,
    ) -> None:
        self.goal_service = goal_service
        self.task_service = task_service
        self.orchestrator = orchestrator

    async def build_plan(
        self,
        goal_id: UUID,
        *,
        description: str | None = None,
        metadata: PlanningMetadata | None = None,
    ) -> tuple[Goal, GoalPlan]:
        goal = await self.goal_service.get_goal(goal_id)
        goal_input = self._build_goal_input(goal, description=description, metadata=metadata)
        return goal, self.orchestrator.build_plan(goal_input)

    async def materialize_tasks(
        self,
        goal_id: UUID,
        *,
        description: str | None = None,
        metadata: PlanningMetadata | None = None,
        limit: int | None = None,
    ) -> tuple[Goal, GoalPlan, list[TaskRead]]:
        goal, plan = await self.build_plan(goal_id, description=description, metadata=metadata)
        selected_tasks = plan.tasks[:limit] if limit is not None else plan.tasks
        existing_titles = {
            self._normalize_title(task.title)
            for task in await self.task_service.list_tasks()
            if task.goal_id == goal.id
        }
        created: list[TaskRead] = []
        for action_task in selected_tasks:
            normalized_title = self._normalize_title(action_task.title)
            if normalized_title in existing_titles:
                continue
            task = await self.task_service.create_task(
                self._task_payload_from_action(goal, plan, action_task)
            )
            created.append(await self.task_service.serialize_task(task))
            existing_titles.add(normalized_title)
        return goal, plan, created

    def _build_goal_input(
        self,
        goal: Goal,
        *,
        description: str | None,
        metadata: PlanningMetadata | None,
    ) -> GoalInput:
        return GoalInput(
            id=goal.id,
            user_id=SYSTEM_USER_ID,
            title=goal.name,
            description=description,
            metadata=metadata or PlanningMetadata(),
            created_at=goal.created_at or datetime.now(timezone.utc),
        )

    def _task_payload_from_action(
        self,
        goal: Goal,
        plan: GoalPlan,
        action_task: ActionTask,
    ) -> TaskCreate:
        deadline = None
        if plan.goal.metadata.target_date is not None:
            deadline = datetime.combine(
                plan.goal.metadata.target_date,
                time(hour=23, minute=59),
                tzinfo=timezone.utc,
            )
        notes = self._build_notes(action_task)
        return TaskCreate(
            title=action_task.title,
            duration=action_task.estimated_duration,
            priority=TaskPriority[action_task.priority.name],
            deadline=deadline,
            energy_level=EnergyLevel[action_task.energy_requirement.name],
            is_fixed=False,
            can_split=action_task.focus_requirement.name != "LIGHT",
            buffer_time=10 if action_task.quick_win else 15,
            goal_id=goal.id,
            notes=notes,
            alarm_enabled=action_task.priority.name in {"VERY_HIGH", "HIGH"},
        )

    def _build_notes(self, action_task: ActionTask) -> str:
        details = [
            "[Goal Breakdown]",
            action_task.description.strip(),
            f"Focus: {action_task.focus_requirement.name}",
            f"Confidence: {action_task.execution_confidence:.2f}",
            f"Stage: {action_task.progressive_stage}",
        ]
        if action_task.tags:
            details.append(f"Tags: {', '.join(action_task.tags)}")
        return "\n".join(details)

    @staticmethod
    def _normalize_title(title: str) -> str:
        return " ".join(title.casefold().split())
