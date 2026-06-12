from __future__ import annotations

import asyncio
from dataclasses import dataclass
from uuid import uuid4

from app.assistant.action_router import AssistantActionRouter
from app.assistant.intent_parser import AssistantIntentParser
from app.assistant.models import AssistantContext, AssistantIntent, ParsedAssistantIntent
from app.models.enums import TaskPriority, TaskStatus


EMPTY_CONTEXT = AssistantContext(
    today_tasks=[],
    queue_tasks=[],
    goals=[],
    stats_summary={"overload_status": "low"},
)


def test_rule_parser_supports_v1_commands_without_openai() -> None:
    parser = AssistantIntentParser()
    cases = {
        "Add gym for 60 minutes": AssistantIntent.CREATE_TASK,
        "Plan my day": AssistantIntent.PLAN_DAY,
        "Move gym to today": AssistantIntent.MOVE_TASK_TO_TODAY,
        "Move gym back to queue": AssistantIntent.MOVE_TASK_TO_QUEUE,
        "Move skipped tasks to Queue": AssistantIntent.MOVE_TASK_TO_QUEUE,
        "Mark gym complete": AssistantIntent.COMPLETE_TASK,
        "Complete gym": AssistantIntent.COMPLETE_TASK,
        "Skip gym": AssistantIntent.SKIP_TASK,
        "Reschedule today": AssistantIntent.RESCHEDULE_TODAY,
        "Break down GMAT goal": AssistantIntent.BREAKDOWN_GOAL,
        "What should I do now?": AssistantIntent.WHAT_NOW,
        "Is my day overloaded?": AssistantIntent.OVERLOAD_CHECK,
    }

    for message, expected in cases.items():
        assert parser._parse_with_rules(message).intent == expected

    created = parser._parse_with_rules("Add gym for 60 minutes")
    assert created.title == "gym"
    assert created.duration == 60
    assert parser._parse_with_rules("Add a task to study at 8 PM").title == "study"
    assert parser._parse_with_rules("hello there").intent == AssistantIntent.UNSUPPORTED


@dataclass
class StubTask:
    title: str
    status: TaskStatus = TaskStatus.PENDING
    priority: TaskPriority = TaskPriority.MEDIUM
    duration: int = 60
    goal_id: object | None = None
    queue_order: int | None = None
    today_order: int | None = None
    id: object = None

    def __post_init__(self) -> None:
        self.id = self.id or uuid4()


class StubTaskRepository:
    async def max_queue_order(self) -> int:
        return 0


class StubTaskService:
    def __init__(self, tasks: list[StubTask] | None = None) -> None:
        self.tasks = tasks or []
        self.created = []
        self.deleted = []
        self.task_repository = StubTaskRepository()

    async def list_tasks(self):
        return self.tasks

    async def create_task(self, payload):
        task = StubTask(
            title=payload.title,
            duration=payload.duration,
            priority=payload.priority,
            goal_id=payload.goal_id,
            queue_order=1,
        )
        self.created.append(task)
        self.tasks.append(task)
        return task

    async def delete_task(self, task_id):
        self.deleted.append(task_id)


class StubGoalService:
    async def list_goals(self):
        return []


def _router(task_service: StubTaskService) -> AssistantActionRouter:
    return AssistantActionRouter(
        task_service=task_service,
        goal_service=StubGoalService(),
        timeline_service=object(),
        reschedule_service=object(),
        stats_service=object(),
        goal_breakdown_service=object(),
    )


def test_create_task_is_linked_to_queue_without_rescheduling() -> None:
    task_service = StubTaskService()
    result = asyncio.run(
        _router(task_service).route(
            ParsedAssistantIntent(
                intent=AssistantIntent.CREATE_TASK,
                title="Gym",
                duration=60,
                explicit=True,
            ),
            EMPTY_CONTEXT,
        )
    )

    assert len(task_service.created) == 1
    assert task_service.created[0].queue_order == 1
    assert task_service.created[0].today_order is None
    assert result.actions[0].type == "create_task"


def test_delete_requires_exact_unambiguous_task_name() -> None:
    task_service = StubTaskService([StubTask("Gym morning"), StubTask("Gym evening")])
    result = asyncio.run(
        _router(task_service).route(
            ParsedAssistantIntent(
                intent=AssistantIntent.DELETE_TASK,
                task_name="gym",
                explicit=True,
            ),
            EMPTY_CONTEXT,
        )
    )

    assert task_service.deleted == []
    assert result.requires_confirmation is True
    assert result.clarification_options == ["Gym morning", "Gym evening"]
