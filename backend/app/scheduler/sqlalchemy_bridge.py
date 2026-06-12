from __future__ import annotations

import re
import uuid
from datetime import date, datetime, time, timezone

from app.models.goal import Goal
from app.models.task import Task
from app.models.time_block import TimeBlock
from app.scheduler.models import (
    AdaptiveTask,
    FixedEvent,
    FocusRequirement,
    SchedulingContext,
    SchedulingMetadata,
    UserProductivityProfile,
)

_TAG_PATTERN = re.compile(r"#([a-zA-Z0-9_-]+)")
_WORD_PATTERN = re.compile(r"[a-zA-Z]{4,}")


class SqlAlchemySchedulingBridge:
    @staticmethod
    def _adaptive_priority(task: Task):
        priority_value = int(task.priority)
        return type(task.priority)(min(priority_value, 4))

    def build_context(
        self,
        *,
        tasks: list[Task],
        fixed_events: list[FixedEvent],
        now: datetime,
    ) -> SchedulingContext:
        adaptive_tasks = [self.to_adaptive_task(task) for task in tasks if task.status.name != "COMPLETED"]
        profile = self.build_profile(tasks)
        return SchedulingContext(
            tasks=adaptive_tasks,
            fixed_events=fixed_events,
            profile=profile,
            now=now,
        )

    def to_fixed_events(self, blocks: list[TimeBlock]) -> list[FixedEvent]:
        return [
            FixedEvent(
                id=block.id,
                title="Locked block" if block.task_id is None else f"Reserved {block.task_id}",
                start_time=block.start_time,
                end_time=block.end_time,
            )
            for block in blocks
        ]

    def to_adaptive_task(self, task: Task) -> AdaptiveTask:
        completion_history = self._completion_history(task)
        confidence = self._completion_confidence(task, completion_history)
        tags = self._derive_tags(task)
        context_key = self._derive_context_key(task, tags)
        focus_requirement = self._focus_requirement(task)
        return AdaptiveTask(
            id=task.id or uuid.uuid4(),
            title=task.title,
            description=task.notes,
            estimated_duration=max(task.duration, 15),
            priority=self._adaptive_priority(task),
            deadline=task.deadline,
            status=task.status,
            energy_level_required=task.energy_level,
            focus_requirement=focus_requirement,
            goal_linkage=str(task.goal_id) if task.goal_id else None,
            completion_history=completion_history,
            tags=tags,
            dependencies=[],
            created_at=task.created_at,
            updated_at=task.updated_at,
            can_split=task.can_split,
            minimum_split_minutes=min(max(task.duration // 2, 30), task.duration),
            buffer_minutes=task.buffer_time,
            scheduling_metadata=SchedulingMetadata(
                goal_importance=self._goal_importance(task.goal),
                completion_confidence=confidence,
                consistency_boost=self._consistency_boost(task),
                fatigue_cost=self._fatigue_cost(task),
                context_key=context_key,
                last_completed_at=task.completed_at,
                skip_count=task.reschedule_count if task.status.name == "SKIPPED" else max(task.reschedule_count - 1, 0),
                procrastination_score=self._procrastination_score(task),
                historical_accuracy=self._historical_accuracy(task),
                source="today_pin" if task.today_order is not None else "queue",
            ),
        )

    def synthetic_now(self, day: date, *, now: datetime) -> datetime:
        if day == now.date():
            return now
        return datetime.combine(day, time(8, 0), tzinfo=timezone.utc)

    @staticmethod
    def _completion_history(task: Task) -> list[bool]:
        history: list[bool] = []
        if task.completed_at is not None:
            history.append(True)
        elif task.status.name == "SKIPPED":
            history.append(False)
        if task.reschedule_count > 0:
            history.extend([False] * min(task.reschedule_count, 3))
        if task.pomodoro_sessions:
            history.extend(True for session in task.pomodoro_sessions if not session.is_break and session.end_time is not None)
        return history[-8:]

    @staticmethod
    def _completion_confidence(task: Task, completion_history: list[bool]) -> float:
        completion_rate = (sum(1 for item in completion_history if item) / len(completion_history)) if completion_history else 0.65
        confidence = completion_rate - (task.reschedule_count * 0.08)
        if task.today_order is not None:
            confidence += 0.12
        if task.status.name == "IN_PROGRESS":
            confidence += 0.1
        return max(0.15, min(confidence, 0.95))

    @staticmethod
    def _goal_importance(goal: Goal | None) -> float:
        if goal is None:
            return 0.5
        return max(0.15, min((6 - goal.priority) / 5, 1.0))

    @staticmethod
    def _consistency_boost(task: Task) -> float:
        if task.today_order is not None:
            return 0.85
        if task.status.name == "IN_PROGRESS":
            return 0.25
        return max(0.0, 0.2 - (task.reschedule_count * 0.03))

    @staticmethod
    def _fatigue_cost(task: Task) -> float:
        baseline = 0.15 if task.energy_level.name == "HIGH" else 0.05
        if task.duration >= 120:
            baseline += 0.15
        return min(baseline, 1.0)

    @staticmethod
    def _procrastination_score(task: Task) -> float:
        penalty = task.reschedule_count / 5
        if task.status.name == "SKIPPED":
            penalty += 0.25
        return min(penalty, 1.0)

    @staticmethod
    def _historical_accuracy(task: Task) -> float:
        worked_minutes = sum(
            session.duration_minutes for session in task.pomodoro_sessions if not session.is_break
        )
        if worked_minutes <= 0:
            return 1.0
        return max(0.5, min(worked_minutes / max(task.duration, 1), 1.5))

    @staticmethod
    def _focus_requirement(task: Task) -> FocusRequirement:
        if task.duration >= 75 or task.energy_level.name == "HIGH":
            return FocusRequirement.DEEP
        if task.duration >= 35:
            return FocusRequirement.MODERATE
        return FocusRequirement.LIGHT

    def _derive_tags(self, task: Task) -> list[str]:
        tags = list({match.lower() for match in _TAG_PATTERN.findall(task.notes or "")})
        if tags:
            return sorted(tags)
        goal_name = task.goal.name if task.goal else ""
        keywords = [word.lower() for word in _WORD_PATTERN.findall(goal_name or task.title)]
        return sorted(set(keywords[:3]))

    @staticmethod
    def _derive_context_key(task: Task, tags: list[str]) -> str:
        if task.goal_id is not None:
            return f"goal:{task.goal_id}"
        if tags:
            return f"tags:{'|'.join(sorted(tags))}"
        return f"title:{task.title.split()[0].lower()}"

    @staticmethod
    def build_profile(tasks: list[Task]) -> UserProductivityProfile:
        if not tasks:
            seed = uuid.uuid5(uuid.NAMESPACE_DNS, "igris-scheduler")
            return UserProductivityProfile(user_id=seed)
        seed = tasks[0].goal_id or uuid.uuid5(uuid.NAMESPACE_DNS, "igris-scheduler")
        considered = [task for task in tasks if task.status.name in {"COMPLETED", "SKIPPED", "IN_PROGRESS"}]
        completions = sum(1 for task in considered if task.status.name == "COMPLETED")
        average_completion = completions / len(considered) if considered else 0.65
        context_keys = [
            f"goal:{task.goal_id}"
            for task in tasks
            if task.goal_id is not None
        ]
        return UserProductivityProfile(
            user_id=uuid.uuid5(uuid.NAMESPACE_DNS, str(seed)),
            average_daily_completion_rate=max(0.1, min(average_completion, 0.95)),
            deep_work_tolerance_minutes=180,
            max_focus_blocks_per_day=3,
            preferred_context_clusters=sorted(set(context_keys))[:5],
            interruption_sensitivity=min(sum(task.reschedule_count for task in tasks) / max(len(tasks) * 3, 1), 1.0),
        )
