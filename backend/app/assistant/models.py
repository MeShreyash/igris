from __future__ import annotations

from enum import Enum
from typing import Any

from pydantic import BaseModel, Field


class AssistantIntent(str, Enum):
    CREATE_TASK = "create_task"
    EDIT_TASK = "edit_task"
    DELETE_TASK = "delete_task"
    COMPLETE_TASK = "complete_task"
    SKIP_TASK = "skip_task"
    MOVE_TASK_TO_TODAY = "move_task_to_today"
    MOVE_TASK_TO_QUEUE = "move_task_to_queue"
    RESCHEDULE_TODAY = "reschedule_today"
    PLAN_DAY = "plan_day"
    BREAKDOWN_GOAL = "breakdown_goal"
    SUMMARIZE_TODAY = "summarize_today"
    OVERLOAD_CHECK = "overload_check"
    WHAT_NOW = "what_now"
    CREATE_GOAL = "create_goal"
    UPDATE_GOAL = "update_goal"
    UNSUPPORTED = "unsupported"


class ParsedAssistantIntent(BaseModel):
    intent: AssistantIntent
    task_name: str | None = None
    goal_name: str | None = None
    title: str | None = None
    duration: int | None = Field(default=None, ge=1, le=1440)
    priority: int | None = Field(default=None, ge=1, le=5)
    explicit: bool = False
    source: str = "rule"


class AssistantContext(BaseModel):
    today_tasks: list[dict[str, Any]]
    queue_tasks: list[dict[str, Any]]
    goals: list[dict[str, Any]]
    stats_summary: dict[str, Any]
    active_timer: dict[str, Any] | None = None
