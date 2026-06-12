from __future__ import annotations

from typing import Any

from pydantic import BaseModel, Field

from app.schemas.goal import GoalRead
from app.schemas.task import TaskRead
from app.schemas.timeline import DayScheduleRead


class AssistantChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=4000)


class AssistantAction(BaseModel):
    type: str
    target_id: str | None = None
    summary: str
    status: str = "applied"
    data: dict[str, Any] = Field(default_factory=dict)


class AssistantChatResponse(BaseModel):
    reply: str
    message: str
    intent: str
    actions: list[AssistantAction]
    tasks: list[TaskRead]
    goals: list[GoalRead]
    updated_timeline: DayScheduleRead | None = None
    requires_confirmation: bool = False
    clarification_options: list[str] = Field(default_factory=list)
    parser_source: str = "rule"
