from __future__ import annotations

from app.assistant.action_router import AssistantActionRouter
from app.assistant.context_builder import AssistantContextBuilder
from app.assistant.intent_parser import AssistantIntentParser
from app.schemas.assistant import AssistantChatRequest, AssistantChatResponse
from app.schemas.goal import GoalRead
from app.services.task_service import TaskService


class AssistantService:
    def __init__(
        self,
        *,
        task_service: TaskService,
        context_builder: AssistantContextBuilder,
        intent_parser: AssistantIntentParser,
        action_router: AssistantActionRouter,
    ) -> None:
        self.task_service = task_service
        self.context_builder = context_builder
        self.intent_parser = intent_parser
        self.action_router = action_router

    async def chat(self, payload: AssistantChatRequest) -> AssistantChatResponse:
        context = await self.context_builder.build()
        parsed = await self.intent_parser.parse(payload.message, context)
        result = await self.action_router.route(parsed, context)
        tasks = [
            await self.task_service.serialize_task(task)
            for task in await self.task_service.list_tasks()
        ]
        goals = [
            GoalRead.model_validate(goal)
            for goal in await self.action_router.goal_service.list_goals()
        ]
        return AssistantChatResponse(
            reply=result.message,
            message=result.message,
            intent=parsed.intent.value,
            actions=result.actions,
            tasks=tasks,
            goals=goals,
            updated_timeline=result.updated_timeline,
            requires_confirmation=result.requires_confirmation,
            clarification_options=result.clarification_options,
            parser_source=parsed.source,
        )
