from __future__ import annotations

import json
import re

from openai import AsyncOpenAI

from app.assistant.models import AssistantContext, AssistantIntent, ParsedAssistantIntent
from app.core.config import settings
from app.core.logging import get_logger

logger = get_logger(__name__)


class AssistantIntentParser:
    def __init__(self) -> None:
        self.client = AsyncOpenAI(api_key=settings.openai_api_key) if settings.openai_api_key else None

    async def parse(self, message: str, context: AssistantContext) -> ParsedAssistantIntent:
        if self.client is not None:
            try:
                return await self._parse_with_openai(message, context)
            except Exception:
                logger.warning("assistant_openai_parse_failed", exc_info=True)
        return self._parse_with_rules(message)

    async def _parse_with_openai(
        self,
        message: str,
        context: AssistantContext,
    ) -> ParsedAssistantIntent:
        response = await self.client.responses.create(
            model=settings.openai_model,
            input=[
                {
                    "role": "system",
                    "content": (
                        "Extract one Igris assistant intent. Return JSON only with keys: "
                        "intent, task_name, goal_name, title, duration, priority, explicit. "
                        f"Allowed intents: {', '.join(item.value for item in AssistantIntent)}. "
                        "Never invent task or goal names."
                    ),
                },
                {
                    "role": "user",
                    "content": json.dumps(
                        {
                            "message": message,
                            "today_tasks": context.today_tasks,
                            "queue_tasks": context.queue_tasks,
                            "goals": context.goals,
                        }
                    ),
                },
            ],
        )
        parsed = ParsedAssistantIntent.model_validate_json(response.output_text)
        return parsed.model_copy(update={"source": "openai"})

    def _parse_with_rules(self, message: str) -> ParsedAssistantIntent:
        normalized = " ".join(message.strip().split())
        lower = normalized.casefold()

        if lower in {"plan my day", "plan today", "schedule my day"}:
            return ParsedAssistantIntent(intent=AssistantIntent.PLAN_DAY, explicit=True)
        if lower.startswith("reschedule") or lower.startswith("replan"):
            return ParsedAssistantIntent(intent=AssistantIntent.RESCHEDULE_TODAY, explicit=True)
        if "what should i do now" in lower or lower in {"what now", "next task"}:
            return ParsedAssistantIntent(intent=AssistantIntent.WHAT_NOW)
        if "overload" in lower or "too much" in lower or "too full" in lower:
            return ParsedAssistantIntent(intent=AssistantIntent.OVERLOAD_CHECK)
        if "summarize today" in lower or "how did i do today" in lower:
            return ParsedAssistantIntent(intent=AssistantIntent.SUMMARIZE_TODAY)

        goal_name = self._after_keyword(normalized, r"(?:break\s+down|breakdown)\s+")
        if goal_name:
            return ParsedAssistantIntent(
                intent=AssistantIntent.BREAKDOWN_GOAL,
                goal_name=self._strip_suffix(goal_name, "goal"),
                explicit=True,
            )

        for pattern, intent in (
            (r"(?:move|put)\s+(.+?)\s+(?:to|into)\s+today$", AssistantIntent.MOVE_TASK_TO_TODAY),
            (r"(?:move|put)\s+(.+?)\s+(?:back\s+)?to\s+(?:the\s+)?queue$", AssistantIntent.MOVE_TASK_TO_QUEUE),
            (r"(?:mark\s+)?(.+?)\s+(?:as\s+)?(?:complete|completed|done)$", AssistantIntent.COMPLETE_TASK),
            (r"(?:complete|finish)\s+(.+)$", AssistantIntent.COMPLETE_TASK),
            (r"skip\s+(.+)$", AssistantIntent.SKIP_TASK),
            (r"(?:delete|remove)\s+(?:task\s+)?(.+)$", AssistantIntent.DELETE_TASK),
        ):
            match = re.search(pattern, lower)
            if match:
                return ParsedAssistantIntent(
                    intent=intent,
                    task_name=match.group(1).strip(),
                    explicit=True,
                )

        create_goal = re.match(r"(?:create|add)\s+goal\s+(.+)$", normalized, re.IGNORECASE)
        if create_goal:
            return ParsedAssistantIntent(
                intent=AssistantIntent.CREATE_GOAL,
                goal_name=create_goal.group(1).strip(),
                priority=self._extract_priority(lower),
                explicit=True,
            )

        update_goal = re.match(r"(?:edit|update|change)\s+goal\s+(.+)$", normalized, re.IGNORECASE)
        if update_goal:
            return ParsedAssistantIntent(
                intent=AssistantIntent.UPDATE_GOAL,
                goal_name=self._clean_edit_task_name(update_goal.group(1)),
                priority=self._extract_priority(lower),
                explicit=True,
            )

        create_task = re.match(r"(?:create|add)\s+(?:a\s+)?(?:task\s+)?(.+)$", normalized, re.IGNORECASE)
        if create_task:
            raw_title = create_task.group(1).strip()
            return ParsedAssistantIntent(
                intent=AssistantIntent.CREATE_TASK,
                title=self._clean_task_title(raw_title),
                duration=self._extract_duration(lower),
                priority=self._extract_priority(lower),
                goal_name=self._extract_named_goal(normalized),
                explicit=True,
            )

        edit = re.match(r"(?:edit|update|change)\s+(?:task\s+)?(.+)$", normalized, re.IGNORECASE)
        if edit:
            return ParsedAssistantIntent(
                intent=AssistantIntent.EDIT_TASK,
                task_name=self._clean_edit_task_name(edit.group(1)),
                duration=self._extract_duration(lower),
                priority=self._extract_priority(lower),
                explicit=True,
            )
        return ParsedAssistantIntent(intent=AssistantIntent.UNSUPPORTED)

    @staticmethod
    def _after_keyword(message: str, pattern: str) -> str | None:
        match = re.search(pattern + r"(.+)$", message, re.IGNORECASE)
        return match.group(1).strip() if match else None

    @staticmethod
    def _strip_suffix(value: str, suffix: str) -> str:
        return re.sub(rf"\s+{suffix}$", "", value, flags=re.IGNORECASE).strip()

    def _clean_task_title(self, value: str) -> str:
        value = re.split(
            r"\s+(?:for\s+\d+\s*(?:minutes?|mins?|hours?|hrs?)|at\s+\d{1,2}(?::\d{2})?\s*(?:am|pm)|priority\s+\d|for\s+goal\s+)",
            value,
            maxsplit=1,
            flags=re.IGNORECASE,
        )[0]
        value = re.sub(r"^to\s+", "", value, flags=re.IGNORECASE)
        return value.strip(" .") or "New Task"

    @staticmethod
    def _clean_edit_task_name(value: str) -> str:
        return re.split(
            r"\s+(?:to|for)\s+(?:priority\s+)?\d+",
            value,
            maxsplit=1,
            flags=re.IGNORECASE,
        )[0].strip(" .")

    @staticmethod
    def _extract_duration(text: str) -> int | None:
        match = re.search(r"(\d+)\s*(hours?|hrs?|minutes?|mins?)", text)
        if not match:
            return None
        value = int(match.group(1))
        return min(value * 60 if match.group(2).startswith(("hour", "hr")) else value, 1440)

    @staticmethod
    def _extract_priority(text: str) -> int | None:
        named = {
            "very high priority": 1,
            "high priority": 2,
            "medium priority": 3,
            "low priority": 4,
            "very low priority": 5,
        }
        for label, value in named.items():
            if label in text:
                return value
        match = re.search(r"priority\s*(?:to\s*)?([1-5])", text)
        return int(match.group(1)) if match else None

    @staticmethod
    def _extract_named_goal(message: str) -> str | None:
        match = re.search(r"\bfor\s+goal\s+(.+)$", message, re.IGNORECASE)
        return match.group(1).strip() if match else None
