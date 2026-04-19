from __future__ import annotations

import json
import re
from datetime import datetime, timedelta, timezone
from typing import Any

from app.schemas.assistant import AssistantAction, AssistantChatRequest, AssistantChatResponse
from app.schemas.goal import GoalCreate, GoalRead, GoalUpdate
from app.schemas.task import TaskCreate, TaskRead, TaskUpdate
from app.services.goal_service import GoalService
from app.services.task_service import TaskService
from app.storage.memory_store import MemoryStore

try:
    from openai import OpenAI
except Exception:  # pragma: no cover - optional dependency fallback
    OpenAI = None

from app.core.config import settings


class AssistantService:
    def __init__(self, store: MemoryStore) -> None:
        self.store = store
        self.task_service = TaskService(store)
        self.goal_service = GoalService(store)
        self.client = None
        if OpenAI is not None and settings.openai_api_key:
            self.client = OpenAI(api_key=settings.openai_api_key)

    def chat(self, payload: AssistantChatRequest) -> AssistantChatResponse:
        plan = self._build_plan(payload.message)
        actions = self._execute_actions(plan.get("actions", []))
        reply = plan.get("reply") or self._default_reply(actions)
        tasks = [TaskRead.model_validate(task) for task in self.task_service.list_tasks()]
        goals = [GoalRead.model_validate(goal) for goal in self.goal_service.list_goals()]
        return AssistantChatResponse(
            reply=reply,
            actions=actions,
            tasks=tasks,
            goals=goals,
        )

    def _build_plan(self, message: str) -> dict[str, Any]:
        if self.client is None:
            return self._fallback_plan(message)

        goals = [
            {"id": goal.id, "name": goal.name, "priority": goal.priority}
            for goal in self.goal_service.list_goals()
        ]
        tasks = [
            {
                "id": task.id,
                "title": task.title,
                "priority": task.priority,
                "status": task.status,
                "goal_id": task.goal_id,
            }
            for task in self.task_service.list_tasks()
        ]
        response = self.client.responses.create(
            model=settings.openai_model,
            input=[
                {
                    "role": "system",
                    "content": [
                        {
                            "type": "input_text",
                            "text": (
                                "You are an assistant for a productivity app. "
                                "Return strict JSON with keys reply and actions. "
                                "Each action must use one of: create_task, update_task, delete_task, "
                                "create_goal, update_goal. Include only actions you are confident about. "
                                "For task creation you may include title, priority, goal_id, goal_name, "
                                "duration, scheduled_time, status. For updates include target_id and changed fields."
                            ),
                        }
                    ],
                },
                {
                    "role": "user",
                    "content": [
                        {
                            "type": "input_text",
                            "text": json.dumps(
                                {
                                    "message": message,
                                    "goals": goals,
                                    "tasks": tasks,
                                    "now_utc": datetime.now(timezone.utc).isoformat(),
                                }
                            ),
                        }
                    ],
                },
            ],
        )
        try:
            return json.loads(response.output_text)
        except json.JSONDecodeError:
            return self._fallback_plan(message)

    def _execute_actions(self, raw_actions: list[dict[str, Any]]) -> list[AssistantAction]:
        executed: list[AssistantAction] = []
        for action in raw_actions:
            action_type = action.get("type")
            if action_type == "create_task":
                goal_id = self._resolve_goal_id(action)
                if goal_id is None:
                    continue
                scheduled_time = self._parse_datetime(action.get("scheduled_time"))
                task = self.task_service.create_task(
                    TaskCreate(
                        title=action.get("title", "New Task"),
                        duration=max(int(action.get("duration", 60)), 15),
                        priority=min(max(int(action.get("priority", 3)), 1), 5),
                        goal_id=goal_id,
                        status=action.get("status", "pending"),
                        scheduled_time=scheduled_time,
                    )
                )
                executed.append(
                    AssistantAction(
                        type=action_type,
                        target_id=task.id,
                        summary=f"Created task {task.title}",
                    )
                )
            elif action_type == "update_task":
                target_id = self._resolve_task_id(action)
                if target_id is None:
                    continue
                update_data: dict[str, Any] = {}
                for field in ("title", "duration", "priority", "status", "actual_time_spent"):
                    if field in action and action[field] is not None:
                        update_data[field] = action[field]
                if "goal_id" in action or "goal_name" in action:
                    goal_id = self._resolve_goal_id(action)
                    if goal_id is not None:
                        update_data["goal_id"] = goal_id
                if "scheduled_time" in action:
                    update_data["scheduled_time"] = self._parse_datetime(action.get("scheduled_time"))
                task = self.task_service.update_task(target_id, TaskUpdate(**update_data))
                executed.append(
                    AssistantAction(
                        type=action_type,
                        target_id=task.id,
                        summary=f"Updated task {task.title}",
                    )
                )
            elif action_type == "delete_task":
                target_id = self._resolve_task_id(action)
                if target_id is None:
                    continue
                task = self.task_service.get_task(target_id)
                self.task_service.delete_task(target_id)
                executed.append(
                    AssistantAction(
                        type=action_type,
                        target_id=target_id,
                        summary=f"Deleted task {task.title}",
                    )
                )
            elif action_type == "create_goal":
                goal = self.goal_service.create_goal(
                    GoalCreate(
                        name=action.get("name", "New Goal"),
                        priority=min(max(int(action.get("priority", 3)), 1), 5),
                    )
                )
                executed.append(
                    AssistantAction(
                        type=action_type,
                        target_id=goal.id,
                        summary=f"Created goal {goal.name}",
                    )
                )
            elif action_type == "update_goal":
                target_id = self._resolve_goal_id(action)
                if target_id is None:
                    continue
                goal = self.goal_service.update_goal(
                    target_id,
                    GoalUpdate(
                        name=action.get("name"),
                        priority=action.get("priority"),
                    ),
                )
                executed.append(
                    AssistantAction(
                        type=action_type,
                        target_id=goal.id,
                        summary=f"Updated goal {goal.name}",
                    )
                )
        return executed

    def _default_reply(self, actions: list[AssistantAction]) -> str:
        if not actions:
            return "I understood the message, but I need a little more detail before changing anything."
        return "I updated your system and synced the latest tasks and goals."

    def _resolve_goal_id(self, action: dict[str, Any]) -> str | None:
        if isinstance(action.get("goal_id"), str) and action["goal_id"] in self.store.goals:
            return action["goal_id"]
        goal_name = str(action.get("goal_name") or "").strip().lower()
        if goal_name:
            for goal in self.store.goals.values():
                if goal.name.lower() == goal_name:
                    return goal.id
        return next(iter(self.store.goals.keys()), None)

    def _resolve_task_id(self, action: dict[str, Any]) -> str | None:
        if isinstance(action.get("target_id"), str) and action["target_id"] in self.store.tasks:
            return action["target_id"]
        title = str(action.get("title") or action.get("task_title") or "").strip().lower()
        if title:
            for task in self.store.tasks.values():
                if task.title.lower() == title:
                    return task.id
        return None

    def _parse_datetime(self, value: Any) -> datetime | None:
        if value in (None, "", "null"):
            return None
        if isinstance(value, str):
            try:
                parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
                return parsed if parsed.tzinfo is not None else parsed.replace(tzinfo=timezone.utc)
            except ValueError:
                return None
        return None

    def _fallback_plan(self, message: str) -> dict[str, Any]:
        normalized = message.strip()
        lower = normalized.lower()
        actions: list[dict[str, Any]] = []

        if lower.startswith("create goal") or lower.startswith("add goal"):
            name = normalized.split("goal", 1)[-1].strip(" :")
            actions.append({"type": "create_goal", "name": name or "New Goal", "priority": 3})
        elif "rename goal" in lower or "update goal" in lower:
            goal = self._find_named_goal(lower)
            if goal is not None:
                new_name = normalized.split("to")[-1].strip()
                actions.append({"type": "update_goal", "goal_id": goal.id, "name": new_name or goal.name})
        elif "delete task" in lower or "remove task" in lower:
            task = self._find_named_task(lower)
            if task is not None:
                actions.append({"type": "delete_task", "target_id": task.id})
        elif "change" in lower or "update" in lower or "move" in lower:
            task = self._find_named_task(lower)
            if task is not None:
                update_action: dict[str, Any] = {"type": "update_task", "target_id": task.id}
                time_match = re.search(r"(\d{1,2})(?::(\d{2}))?\s*(am|pm)", lower)
                if time_match:
                    scheduled_time = self._next_time_from_match(time_match)
                    update_action["scheduled_time"] = scheduled_time.isoformat()
                if "priority" in lower:
                    priority_match = re.search(r"(priority)\s*(?:to)?\s*(\d)", lower)
                    if priority_match:
                        update_action["priority"] = int(priority_match.group(2))
                actions.append(update_action)
        elif "complete" in lower or "done" in lower or "finished" in lower:
            task = self._find_named_task(lower)
            if task is not None:
                actions.append({"type": "update_task", "target_id": task.id, "status": "completed"})
        else:
            title = self._extract_task_title(normalized)
            scheduled_time = None
            time_match = re.search(r"(\d{1,2})(?::(\d{2}))?\s*(am|pm)", lower)
            if "tomorrow" in lower:
                scheduled_time = datetime.now(timezone.utc) + timedelta(days=1, hours=9)
            elif time_match:
                scheduled_time = self._next_time_from_match(time_match)

            actions.append(
                {
                    "type": "create_task",
                    "title": title,
                    "duration": self._extract_duration_minutes(lower),
                    "priority": 4 if "high" in lower else 3,
                    "scheduled_time": scheduled_time.isoformat() if scheduled_time else None,
                }
            )

        reply = "I updated your workspace." if actions else "I need a little more detail before I act."
        return {"reply": reply, "actions": actions}

    def _extract_task_title(self, message: str) -> str:
        cleaned = re.sub(r"^(add|create)\s+(a\s+)?task\s+(to|for)?\s*", "", message, flags=re.IGNORECASE)
        cleaned = re.split(r"\bat\b|\btomorrow\b|\bfor\b \d+\b", cleaned, maxsplit=1)[0]
        return cleaned.strip(" .") or "New Task"

    def _extract_duration_minutes(self, text: str) -> int:
        hour_match = re.search(r"(\d+)\s*hour", text)
        minute_match = re.search(r"(\d+)\s*min", text)
        if hour_match:
            return max(int(hour_match.group(1)) * 60, 15)
        if minute_match:
            return max(int(minute_match.group(1)), 15)
        return 60

    def _next_time_from_match(self, match: re.Match[str]) -> datetime:
        hour = int(match.group(1))
        minute = int(match.group(2) or 0)
        meridiem = match.group(3)
        if meridiem == "pm" and hour != 12:
            hour += 12
        if meridiem == "am" and hour == 12:
            hour = 0
        now = datetime.now(timezone.utc)
        scheduled = now.replace(hour=hour, minute=minute, second=0, microsecond=0)
        if scheduled <= now:
            scheduled += timedelta(days=1)
        return scheduled

    def _find_named_task(self, lower_message: str):
        for task in self.store.tasks.values():
            if task.title.lower() in lower_message:
                return task
        return None

    def _find_named_goal(self, lower_message: str):
        for goal in self.store.goals.values():
            if goal.name.lower() in lower_message:
                return goal
        return None
