from __future__ import annotations

import asyncio
from datetime import datetime, timedelta, timezone

from app.schemas.stats import MvpGoalInput, MvpStatsRequest, MvpTaskInput
from app.services.stats_service import StatsService


class _FakeTaskRepository:
    async def list_all(self) -> list[MvpTaskInput]:
        return []


class _FakeGoalRepository:
    async def list_all(self) -> list[MvpGoalInput]:
        return []


def _service() -> StatsService:
    return StatsService(
        task_repository=_FakeTaskRepository(),
        goal_repository=_FakeGoalRepository(),
    )


def test_build_mvp_stats_handles_empty_data() -> None:
    service = _service()

    result = asyncio.run(
        service.build_mvp_stats(MvpStatsRequest(tasks=[], goals=[]))
    )

    assert result.execution.tasks_planned == 0
    assert result.execution.tasks_completed == 0
    assert result.execution.plan_completion_rate == 0.0
    assert result.execution.skip_rate == 0.0
    assert result.execution.planned_minutes == 0
    assert result.execution.completed_minutes == 0
    assert result.execution.overload_status == "low"
    assert result.execution.overflow_count is None
    assert result.insights == [
        "No planned tasks today. Add one important task to build momentum."
    ]


def test_build_mvp_stats_uses_existing_execution_signals() -> None:
    service = _service()
    now = datetime.now(timezone.utc).replace(second=0, microsecond=0)

    tasks = [
        MvpTaskInput(
            id="1",
            title="Deep work",
            duration=90,
            actual_time_spent=80,
            priority=1,
            goal_id="goal-1",
            status="completed",
            created_at=now - timedelta(days=2),
            updated_at=now,
            completed_at=now,
            is_deep_work=True,
            scheduled_for_today=True,
            has_goal=True,
            reschedule_count=1,
        ),
        MvpTaskInput(
            id="2",
            title="Admin block",
            duration=120,
            actual_time_spent=0,
            priority=3,
            goal_id="unassigned",
            status="skipped",
            created_at=now - timedelta(days=1),
            updated_at=now,
            completed_at=None,
            is_deep_work=False,
            scheduled_for_today=True,
            has_goal=False,
            reschedule_count=2,
        ),
        MvpTaskInput(
            id="3",
            title="Follow-up",
            duration=45,
            actual_time_spent=20,
            priority=2,
            goal_id="goal-1",
            status="legacy_state",
            created_at=now - timedelta(days=1),
            updated_at=now,
            completed_at=None,
            is_deep_work=True,
            scheduled_for_today=True,
            has_goal=True,
            reschedule_count=0,
        ),
    ]
    goals = [MvpGoalInput(id="goal-1", name="Career", priority=1)]

    result = asyncio.run(
        service.build_mvp_stats(MvpStatsRequest(tasks=tasks, goals=goals))
    )

    assert result.execution.tasks_planned == 3
    assert result.execution.tasks_completed == 1
    assert result.execution.skipped_tasks == 1
    assert result.execution.plan_completion_rate == 33.33
    assert result.execution.high_priority_completion_rate == 50.0
    assert result.execution.skip_rate == 33.33
    assert result.execution.planned_minutes == 255
    assert result.execution.completed_minutes == 80
    assert result.execution.overload_status == "medium"
    assert result.quality.focus_minutes == 100
    assert result.execution.schedule_stability == 3
    assert result.strategy.goal_alignment_rate == 66.67
    assert "Good focus consistency today." in result.insights


def test_build_mvp_stats_handles_skipped_tasks_marked_today_via_update_time() -> None:
    service = _service()
    now = datetime.now(timezone.utc).replace(second=0, microsecond=0)

    task = MvpTaskInput(
        id="skip-1",
        title="Overflowed task",
        duration=60,
        actual_time_spent=0,
        priority=2,
        goal_id="goal-2",
        status="skipped",
        created_at=now - timedelta(days=1),
        updated_at=now,
        completed_at=None,
        is_deep_work=False,
        scheduled_for_today=False,
        has_goal=True,
        reschedule_count=1,
    )

    result = asyncio.run(
        service.build_mvp_stats(MvpStatsRequest(tasks=[task], goals=[]))
    )

    assert result.execution.tasks_planned == 1
    assert result.execution.skipped_tasks == 1
    assert result.execution.skip_rate == 100.0
    assert result.execution.overload_status == "high"
    assert any("lighter plan" in insight for insight in result.insights)
