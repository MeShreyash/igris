from __future__ import annotations

import re
from datetime import datetime, timedelta, timezone
from uuid import UUID

from app.models.enums import TaskPriority, TaskStatus
from app.schemas.assistant import AssistantAction, AssistantChatRequest, AssistantChatResponse
from app.schemas.goal import GoalCreate, GoalRead
from app.schemas.task import TaskCreate, TaskRead, TaskUpdate
from app.services.goal_service import GoalService
from app.services.reschedule_service import RescheduleService
from app.services.task_service import TaskService
from app.services.timeline_service import TimelineService


class AssistantService:
    def __init__(
        self,
        task_service: TaskService,
        goal_service: GoalService,
        timeline_service: TimelineService,
        reschedule_service: RescheduleService,
    ) -> None:
        self.task_service = task_service
        self.goal_service = goal_service
        self.timeline_service = timeline_service
        self.reschedule_service = reschedule_service

    async def chat(self, payload: AssistantChatRequest) -> AssistantChatResponse:
        actions = await self._execute(payload.message)
        tasks = [await self.task_service.serialize_task(task) for task in await self.task_service.list_tasks()]
        goals = [GoalRead.model_validate(goal) for goal in await self.goal_service.list_goals()]
        reply = self._build_reply(actions)
        return AssistantChatResponse(reply=reply, actions=actions, tasks=tasks, goals=goals)

    async def _execute(self, message: str) -> list[AssistantAction]:
        normalized = message.strip()
        lower = normalized.lower()
        actions: list[AssistantAction] = []

        if lower.startswith("create goal") or lower.startswith("add goal"):
            name = normalized.split("goal", 1)[-1].strip(" :")
            goal = await self.goal_service.create_goal(
                GoalCreate(name=name or "New Goal", priority=3)
            )
            await self.goal_service.goal_repository.session.commit()
            actions.append(
                AssistantAction(
                    type="create_goal",
                    target_id=str(goal.id),
                    summary=f"Created goal {goal.name}",
                )
            )
            return actions

        tasks = await self.task_service.list_tasks()
        goals = await self.goal_service.list_goals()

        if "delete task" in lower or "remove task" in lower:
            task = self._find_task(lower, tasks)
            if task is not None:
                await self.task_service.delete_task(task.id)
                await self.task_service.task_repository.session.commit()
                actions.append(
                    AssistantAction(
                        type="delete_task",
                        target_id=str(task.id),
                        summary=f"Deleted task {task.title}",
                    )
                )
            return actions

        if "complete" in lower or "mark" in lower and "done" in lower:
            task = self._find_task(lower, tasks)
            if task is not None:
                updated = await self.task_service.update_task(
                    task.id,
                    TaskUpdate(status=TaskStatus.COMPLETED),
                )
                await self.task_service.task_repository.session.commit()
                actions.append(
                    AssistantAction(
                        type="complete_task",
                        target_id=str(updated.id),
                        summary=f"Completed task {updated.title}",
                    )
                )
            return actions

        if lower.startswith("reschedule"):
            response = await self.reschedule_service.reschedule()
            await self.task_service.task_repository.session.commit()
            actions.append(
                AssistantAction(
                    type="reschedule",
                    summary=f"Rebuilt the next {len(response.schedules)} day(s) of schedule",
                )
            )
            return actions

        if "move" in lower or "update" in lower or "change" in lower:
            task = self._find_task(lower, tasks)
            if task is not None:
                deadline = self._extract_datetime(lower)
                priority = self._extract_priority(lower)
                updates = TaskUpdate(
                    deadline=deadline if deadline is not None else None,
                    priority=priority,
                )
                updated = await self.task_service.update_task(task.id, updates)
                await self.task_service.task_repository.session.flush()
                await self.reschedule_service.reschedule()
                await self.task_service.task_repository.session.commit()
                actions.append(
                    AssistantAction(
                        type="update_task",
                        target_id=str(updated.id),
                        summary=f"Updated task {updated.title}",
                    )
                )
            return actions

        goal = self._find_goal(lower, goals)
        created = await self.task_service.create_task(
            TaskCreate(
                title=self._extract_title(normalized),
                duration=self._extract_duration(lower),
                priority=self._extract_priority(lower) or TaskPriority.MEDIUM,
                goal_id=goal.id if goal is not None else (goals[0].id if goals else None),
                deadline=self._extract_datetime(lower),
                status=TaskStatus.PENDING,
            )
        )
        await self.task_service.task_repository.session.flush()
        await self.reschedule_service.reschedule()
        await self.task_service.task_repository.session.commit()
        actions.append(
            AssistantAction(
                type="create_task",
                target_id=str(created.id),
                summary=f"Created task {created.title}",
            )
        )
        return actions

    def _build_reply(self, actions: list[AssistantAction]) -> str:
        if not actions:
            return "I understood the request, but I need a bit more detail before changing anything."
        if len(actions) == 1:
            return actions[0].summary
        return "I updated the workspace and synced the latest data."

    def _extract_title(self, message: str) -> str:
        cleaned = re.sub(r"^(add|create)\s+(a\s+)?task\s+(to|for)?\s*", "", message, flags=re.IGNORECASE)
        cleaned = re.split(r"\bby\b|\btomorrow\b|\bnext\b|\bat\b", cleaned, maxsplit=1)[0]
        return cleaned.strip(" .") or "New Task"

    def _extract_duration(self, text: str) -> int:
        hour_match = re.search(r"(\d+)\s*hour", text)
        minute_match = re.search(r"(\d+)\s*min", text)
        if hour_match:
            return max(int(hour_match.group(1)) * 60, 15)
        if minute_match:
            return max(int(minute_match.group(1)), 15)
        return 60

    def _extract_priority(self, text: str) -> TaskPriority | None:
        if "very high" in text:
            return TaskPriority.VERY_HIGH
        if "high" in text:
            return TaskPriority.HIGH
        if "low" in text and "very low" not in text:
            return TaskPriority.LOW
        if "very low" in text:
            return TaskPriority.VERY_LOW
        match = re.search(r"priority\s*(?:to)?\s*(\d)", text)
        if match:
            value = max(1, min(5, int(match.group(1))))
            return TaskPriority(value)
        return None

    def _extract_datetime(self, text: str) -> datetime | None:
        now = datetime.now(timezone.utc)
        day_offset = 1 if "tomorrow" in text else 0
        time_match = re.search(r"(\d{1,2})(?::(\d{2}))?\s*(am|pm)", text)
        if time_match is None:
            return None
        hour = int(time_match.group(1))
        minute = int(time_match.group(2) or 0)
        meridiem = time_match.group(3)
        if meridiem == "pm" and hour != 12:
            hour += 12
        if meridiem == "am" and hour == 12:
            hour = 0
        scheduled = now.replace(hour=hour, minute=minute, second=0, microsecond=0) + timedelta(days=day_offset)
        if scheduled <= now:
            scheduled += timedelta(days=1)
        return scheduled

    def _find_task(self, lower_message: str, tasks: list) -> object | None:
        for task in tasks:
            if task.title.lower() in lower_message:
                return task
        return None

    def _find_goal(self, lower_message: str, goals: list) -> object | None:
        for goal in goals:
            if goal.name.lower() in lower_message:
                return goal
        return None
