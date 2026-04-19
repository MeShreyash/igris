from __future__ import annotations

from pydantic import BaseModel, Field

from app.schemas.goal import GoalRead
from app.schemas.task import TaskRead


class AssistantChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=4000)


class AssistantAction(BaseModel):
    type: str
    target_id: str | None = None
    summary: str


class AssistantChatResponse(BaseModel):
    reply: str
    actions: list[AssistantAction]
    tasks: list[TaskRead]
    goals: list[GoalRead]
