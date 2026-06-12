from __future__ import annotations

from dataclasses import dataclass, field
from datetime import datetime, timezone
from typing import Any

from app.assistant.models import AssistantContext, AssistantIntent, ParsedAssistantIntent
from app.models.enums import TaskPriority, TaskStatus
from app.schemas.assistant import AssistantAction
from app.schemas.goal import GoalCreate, GoalUpdate
from app.schemas.stats import MvpStatsRequest
from app.schemas.task import TaskCreate, TaskOrderPatch, TaskUpdate
from app.schemas.timeline import DayScheduleRead
from app.services.goal_breakdown_service import GoalBreakdownService
from app.services.goal_service import GoalService
from app.services.reschedule_service import RescheduleService
from app.services.stats_service import StatsService
from app.services.task_service import TaskService
from app.services.timeline_service import TimelineService


@dataclass(slots=True)
class AssistantRouteResult:
    message: str
    actions: list[AssistantAction] = field(default_factory=list)
    updated_timeline: DayScheduleRead | None = None
    requires_confirmation: bool = False
    clarification_options: list[str] = field(default_factory=list)


class AssistantActionRouter:
    def __init__(
        self,
        *,
        task_service: TaskService,
        goal_service: GoalService,
        timeline_service: TimelineService,
        reschedule_service: RescheduleService,
        stats_service: StatsService,
        goal_breakdown_service: GoalBreakdownService,
    ) -> None:
        self.task_service = task_service
        self.goal_service = goal_service
        self.timeline_service = timeline_service
        self.reschedule_service = reschedule_service
        self.stats_service = stats_service
        self.goal_breakdown_service = goal_breakdown_service

    async def route(
        self,
        parsed: ParsedAssistantIntent,
        context: AssistantContext,
    ) -> AssistantRouteResult:
        handler = getattr(self, f"_handle_{parsed.intent.value}", None)
        if handler is None:
            return AssistantRouteResult(
                message=(
                    "I can create, edit, move, complete, skip, or delete tasks; "
                    "plan or reschedule today; break down goals; and summarize your day."
                )
            )
        return await handler(parsed, context)

    async def _handle_create_task(
        self,
        parsed: ParsedAssistantIntent,
        _: AssistantContext,
    ) -> AssistantRouteResult:
        goals = await self.goal_service.list_goals()
        goal = self._match_goal(parsed.goal_name, goals) if parsed.goal_name else None
        if parsed.goal_name and goal is None:
            return self._clarify("I could not find that goal.", [item.name for item in goals])
        task = await self.task_service.create_task(
            TaskCreate(
                title=parsed.title or "New Task",
                duration=parsed.duration or 60,
                priority=TaskPriority(parsed.priority or int(TaskPriority.MEDIUM)),
                goal_id=goal.id if goal else None,
                status=TaskStatus.PENDING,
            )
        )
        return self._action(
            "create_task",
            f"Created task {task.title} in Queue.",
            target_id=str(task.id),
            data={"queue_order": task.queue_order, "goal_id": str(task.goal_id) if task.goal_id else None},
        )

    async def _handle_create_goal(
        self,
        parsed: ParsedAssistantIntent,
        _: AssistantContext,
    ) -> AssistantRouteResult:
        goal = await self.goal_service.create_goal(
            GoalCreate(name=parsed.goal_name or "New Goal", priority=parsed.priority or 3)
        )
        return self._action("create_goal", f"Created goal {goal.name}.", target_id=str(goal.id))

    async def _handle_update_goal(
        self,
        parsed: ParsedAssistantIntent,
        _: AssistantContext,
    ) -> AssistantRouteResult:
        goals = await self.goal_service.list_goals()
        goal = self._match_goal(parsed.goal_name, goals)
        if goal is None:
            return self._clarify("Which goal should I update?", [item.name for item in goals])
        if parsed.priority is None:
            return AssistantRouteResult(message="Tell me the new priority for that goal.")
        updated = await self.goal_service.update_goal(
            goal.id,
            GoalUpdate(priority=parsed.priority),
        )
        return self._action("update_goal", f"Updated goal {updated.name}.", target_id=str(updated.id))

    async def _handle_edit_task(
        self,
        parsed: ParsedAssistantIntent,
        _: AssistantContext,
    ) -> AssistantRouteResult:
        task, options = await self._resolve_task(parsed.task_name)
        if task is None:
            return self._clarify("Which task should I edit?", options)
        if parsed.duration is None and parsed.priority is None:
            return AssistantRouteResult(message="Tell me the new duration or priority for that task.")
        updates: dict[str, object] = {}
        if parsed.duration is not None:
            updates["duration"] = parsed.duration
        if parsed.priority is not None:
            updates["priority"] = TaskPriority(parsed.priority)
        updated = await self.task_service.update_task(
            task.id,
            TaskUpdate(**updates),
        )
        timeline = await self._reschedule("assistant_edit_task")
        return self._action(
            "edit_task",
            f"Updated task {updated.title}.",
            target_id=str(updated.id),
            timeline=timeline,
        )

    async def _handle_delete_task(
        self,
        parsed: ParsedAssistantIntent,
        _: AssistantContext,
    ) -> AssistantRouteResult:
        if not parsed.explicit:
            return AssistantRouteResult(
                message="Please explicitly confirm the exact task name you want to delete.",
                requires_confirmation=True,
            )
        task, options = await self._resolve_task(parsed.task_name, exact_only=True)
        if task is None:
            return self._clarify(
                "Delete requires an exact task name. Which task should I delete?",
                options,
                requires_confirmation=True,
            )
        await self.task_service.delete_task(task.id)
        timeline = await self._reschedule("assistant_delete_task")
        return self._action(
            "delete_task",
            f"Deleted task {task.title}.",
            target_id=str(task.id),
            timeline=timeline,
        )

    async def _handle_complete_task(self, parsed: ParsedAssistantIntent, _: AssistantContext) -> AssistantRouteResult:
        return await self._set_task_status(parsed, TaskStatus.COMPLETED, "complete_task", "Completed")

    async def _handle_skip_task(self, parsed: ParsedAssistantIntent, _: AssistantContext) -> AssistantRouteResult:
        return await self._set_task_status(parsed, TaskStatus.SKIPPED, "skip_task", "Skipped")

    async def _handle_move_task_to_today(
        self,
        parsed: ParsedAssistantIntent,
        _: AssistantContext,
    ) -> AssistantRouteResult:
        task, options = await self._resolve_task(parsed.task_name)
        if task is None:
            return self._clarify("Which task should I move to Today?", options)
        tasks = await self.task_service.list_tasks()
        next_order = max((item.today_order for item in tasks if item.today_order is not None), default=-1) + 1
        await self.task_service.update_task(
            task.id,
            TaskUpdate(status=TaskStatus.PENDING, today_order=next_order, queue_order=None),
        )
        timeline = await self._reschedule("assistant_move_to_today")
        return self._action(
            "move_task_to_today",
            f"Moved {task.title} to Today.",
            target_id=str(task.id),
            timeline=timeline,
        )

    async def _handle_move_task_to_queue(
        self,
        parsed: ParsedAssistantIntent,
        _: AssistantContext,
    ) -> AssistantRouteResult:
        if self._normalize(parsed.task_name or "") in {"skipped tasks", "all skipped tasks"}:
            tasks = await self.task_service.list_tasks()
            skipped = [task for task in tasks if task.status == TaskStatus.SKIPPED]
            if not skipped:
                return AssistantRouteResult(message="There are no skipped tasks to move.")
            next_order = await self.task_service.task_repository.max_queue_order() + 1
            for offset, task in enumerate(skipped):
                await self.task_service.update_task(
                    task.id,
                    TaskUpdate(
                        status=TaskStatus.PENDING,
                        today_order=None,
                        queue_order=next_order + offset,
                    ),
                )
            timeline = await self._reschedule("assistant_move_skipped_to_queue")
            return self._action(
                "move_task_to_queue",
                f"Moved {len(skipped)} skipped task(s) back to Queue.",
                timeline=timeline,
                data={"moved_count": len(skipped)},
            )
        task, options = await self._resolve_task(parsed.task_name)
        if task is None:
            return self._clarify("Which task should I move to Queue?", options)
        next_order = await self.task_service.task_repository.max_queue_order() + 1
        await self.task_service.update_task(
            task.id,
            TaskUpdate(status=TaskStatus.PENDING, today_order=None, queue_order=next_order),
        )
        timeline = await self._reschedule("assistant_move_to_queue")
        return self._action(
            "move_task_to_queue",
            f"Moved {task.title} back to Queue.",
            target_id=str(task.id),
            timeline=timeline,
        )

    async def _handle_reschedule_today(
        self,
        _: ParsedAssistantIntent,
        __: AssistantContext,
    ) -> AssistantRouteResult:
        timeline = await self._reschedule("assistant_reschedule_today")
        return self._action("reschedule_today", "Today has been rescheduled.", timeline=timeline)

    async def _handle_plan_day(
        self,
        _: ParsedAssistantIntent,
        __: AssistantContext,
    ) -> AssistantRouteResult:
        tasks = await self.task_service.list_tasks()
        candidates = sorted(
            (
                task
                for task in tasks
                if task.today_order is None and task.status == TaskStatus.PENDING
            ),
            key=lambda task: (int(task.priority), task.queue_order or 10_000, task.created_at),
        )[:5]
        if not candidates:
            return AssistantRouteResult(message="Queue has no pending tasks to plan.")
        existing = sorted(
            (task for task in tasks if task.today_order is not None and task.status == TaskStatus.PENDING),
            key=lambda task: task.today_order or 0,
        )
        patches = [
            TaskOrderPatch(id=task.id, today_order=index, queue_order=None)
            for index, task in enumerate([*existing, *candidates])
        ]
        await self.task_service.reorder_tasks(patches)
        timeline = await self._reschedule("assistant_plan_day")
        return self._action(
            "plan_day",
            f"Planned {len(candidates)} Queue task(s) into Today.",
            timeline=timeline,
            data={"planned_count": len(candidates)},
        )

    async def _handle_breakdown_goal(
        self,
        parsed: ParsedAssistantIntent,
        _: AssistantContext,
    ) -> AssistantRouteResult:
        goals = await self.goal_service.list_goals()
        goal = self._match_goal(parsed.goal_name, goals)
        if goal is None:
            return self._clarify("Which goal should I break down?", [item.name for item in goals])
        _, plan, created = await self.goal_breakdown_service.materialize_tasks(goal.id)
        return self._action(
            "breakdown_goal",
            (
                f"Created {len(created)} suggested Queue task(s) for {goal.name}."
                if created
                else f"The suggested tasks for {goal.name} already exist in Queue."
            ),
            target_id=str(goal.id),
            data={
                "objectives": len(plan.objectives),
                "milestones": len(plan.milestones),
                "created_tasks": len(created),
            },
        )

    async def _handle_what_now(
        self,
        _: ParsedAssistantIntent,
        context: AssistantContext,
    ) -> AssistantRouteResult:
        if context.active_timer:
            task = self._context_task(context.active_timer["task_id"], context.today_tasks)
            if task:
                return AssistantRouteResult(message=f"Continue {task['title']}. Your focus session is active.")
        if context.today_tasks:
            task = context.today_tasks[0]
            return AssistantRouteResult(message=f"Start with {task['title']} for {task['duration']} minutes.")
        return AssistantRouteResult(message="Today is empty. Move one important task from Queue to build momentum.")

    async def _handle_overload_check(
        self,
        _: ParsedAssistantIntent,
        context: AssistantContext,
    ) -> AssistantRouteResult:
        status = context.stats_summary.get("overload_status", "low")
        advice = {
            "high": "Today looks overloaded. Keep only the most important tasks.",
            "medium": "Today is fairly full. Protect buffers and avoid adding more work.",
            "low": "Today looks realistic.",
        }[status]
        return AssistantRouteResult(message=advice)

    async def _handle_summarize_today(
        self,
        _: ParsedAssistantIntent,
        context: AssistantContext,
    ) -> AssistantRouteResult:
        stats = context.stats_summary
        return AssistantRouteResult(
            message=(
                f"Plan completion is {stats.get('completion_rate', 0):.0f}%, "
                f"skip rate is {stats.get('skip_rate', 0):.0f}%, and you logged "
                f"{stats.get('focus_minutes', 0)} focus minutes."
            )
        )

    async def _handle_unsupported(
        self,
        _: ParsedAssistantIntent,
        __: AssistantContext,
    ) -> AssistantRouteResult:
        return AssistantRouteResult(
            message=(
                "I did not apply any changes. Try: “Add gym for 60 minutes”, "
                "“Plan my day”, or “What should I do now?”"
            )
        )

    async def _set_task_status(
        self,
        parsed: ParsedAssistantIntent,
        status: TaskStatus,
        action_type: str,
        verb: str,
    ) -> AssistantRouteResult:
        task, options = await self._resolve_task(parsed.task_name)
        if task is None:
            return self._clarify(f"Which task should be {verb.casefold()}?", options)
        updated = await self.task_service.update_task(task.id, TaskUpdate(status=status))
        timeline = await self._reschedule(f"assistant_{action_type}")
        return self._action(
            action_type,
            f"{verb} task {updated.title}.",
            target_id=str(updated.id),
            timeline=timeline,
        )

    async def _resolve_task(self, name: str | None, *, exact_only: bool = False):
        tasks = await self.task_service.list_tasks()
        if not name:
            return None, [task.title for task in tasks[:5]]
        normalized = self._normalize(name)
        exact = [task for task in tasks if self._normalize(task.title) == normalized]
        if len(exact) == 1:
            return exact[0], []
        candidates = [
            task for task in tasks if normalized in self._normalize(task.title) or self._normalize(task.title) in normalized
        ]
        if not exact_only and len(candidates) == 1:
            return candidates[0], []
        return None, [task.title for task in (exact or candidates)[:5]]

    def _match_goal(self, name: str | None, goals):
        if not name:
            return None
        normalized = self._normalize(name)
        exact = [goal for goal in goals if self._normalize(goal.name) == normalized]
        if len(exact) == 1:
            return exact[0]
        candidates = [goal for goal in goals if normalized in self._normalize(goal.name)]
        return candidates[0] if len(candidates) == 1 else None

    async def _reschedule(self, trigger: str) -> DayScheduleRead:
        response = await self.reschedule_service.reschedule(trigger=trigger)
        if response.schedules:
            return response.schedules[0]
        return await self.timeline_service.get_day_schedule(datetime.now(timezone.utc).date())

    @staticmethod
    def _normalize(value: str) -> str:
        return " ".join(value.casefold().split())

    @staticmethod
    def _context_task(task_id: str, tasks: list[dict[str, Any]]) -> dict[str, Any] | None:
        return next((task for task in tasks if task["id"] == task_id), None)

    @staticmethod
    def _action(
        action_type: str,
        message: str,
        *,
        target_id: str | None = None,
        timeline: DayScheduleRead | None = None,
        data: dict[str, Any] | None = None,
    ) -> AssistantRouteResult:
        return AssistantRouteResult(
            message=message,
            updated_timeline=timeline,
            actions=[
                AssistantAction(
                    type=action_type,
                    target_id=target_id,
                    summary=message,
                    status="applied",
                    data=data or {},
                )
            ],
        )

    @staticmethod
    def _clarify(
        message: str,
        options: list[str],
        *,
        requires_confirmation: bool = False,
    ) -> AssistantRouteResult:
        return AssistantRouteResult(
            message=message,
            clarification_options=options,
            requires_confirmation=requires_confirmation,
        )
