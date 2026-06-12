from __future__ import annotations

from datetime import datetime, timedelta, timezone
from uuid import uuid4

from app.models.enums import EnergyLevel, TaskPriority, TaskStatus, TimeBlockKind
from app.models.goal import Goal
from app.models.task import Task
from app.models.time_block import TimeBlock
from app.scheduler.constants import build_scheduling_weights
from app.scheduler.heuristics import SchedulingHeuristics
from app.scheduler.orchestrator import AdaptiveSchedulingOrchestrator
from app.scheduler.overflow_engine import OverflowEngine
from app.scheduler.recovery_engine import RecoveryEngine
from app.scheduler.runtime import AdaptiveScheduleRuntime
from app.scheduler.sqlalchemy_bridge import SqlAlchemySchedulingBridge
from app.scheduler.task_placement_engine import TaskPlacementEngine
from app.scheduler.time_block_manager import TimeBlockManager
from app.scheduler.timeline_builder import TimelineBuilder
from app.scheduler.workload_analyzer import WorkloadAnalyzer


def _runtime() -> AdaptiveScheduleRuntime:
    weights = build_scheduling_weights()
    heuristics = SchedulingHeuristics(weights)
    workload_analyzer = WorkloadAnalyzer()
    timeline_builder = TimelineBuilder()
    task_placement_engine = TaskPlacementEngine(heuristics)
    return AdaptiveScheduleRuntime(
        bridge=SqlAlchemySchedulingBridge(),
        orchestrator=AdaptiveSchedulingOrchestrator(
            heuristics=heuristics,
            overflow_engine=OverflowEngine(),
            recovery_engine=RecoveryEngine(),
            workload_analyzer=workload_analyzer,
            timeline_builder=timeline_builder,
            task_placement_engine=task_placement_engine,
        ),
        timeline_builder=timeline_builder,
        workload_analyzer=workload_analyzer,
        placement_engine=task_placement_engine,
        time_block_manager=TimeBlockManager(),
    )


def _task(
    *,
    title: str,
    priority: TaskPriority,
    duration: int,
    created_at: datetime,
    deadline: datetime | None = None,
    today_order: int | None = None,
    queue_order: int | None = None,
    can_split: bool = False,
    status: TaskStatus = TaskStatus.PENDING,
) -> Task:
    goal = Goal(id=uuid4(), name="GMAT Prep", priority=1)
    task = Task(
        id=uuid4(),
        title=title,
        duration=duration,
        priority=priority,
        deadline=deadline,
        created_at=created_at,
        updated_at=created_at,
        energy_level=EnergyLevel.MEDIUM,
        is_fixed=False,
        can_split=can_split,
        buffer_time=15,
        status=status,
        goal=goal,
        goal_id=goal.id,
        today_order=today_order,
        queue_order=queue_order,
        reschedule_count=0,
        alarm_enabled=False,
    )
    return task


def test_runtime_preserves_explicit_today_order_before_backlog() -> None:
    runtime = _runtime()
    now = datetime.now(timezone.utc).replace(hour=8, minute=0, second=0, microsecond=0)
    tasks = [
        _task(
            title="Pinned first",
            priority=TaskPriority.HIGH,
            duration=45,
            created_at=now - timedelta(days=1),
            today_order=0,
        ),
        _task(
            title="Pinned second",
            priority=TaskPriority.MEDIUM,
            duration=45,
            created_at=now - timedelta(days=1),
            today_order=1,
        ),
        _task(
            title="Backlog item",
            priority=TaskPriority.VERY_HIGH,
            duration=45,
            created_at=now - timedelta(days=1),
            queue_order=0,
        ),
    ]

    result = runtime.build_schedule(
        tasks=tasks,
        locked_blocks=[],
        preserved_blocks=[],
        target_date=now.date(),
        horizon_days=1,
        now=now,
    )

    task_blocks = [block for block in result.generated_blocks if block.kind == TimeBlockKind.TASK]
    assert task_blocks[0].task_id == tasks[0].id
    assert task_blocks[1].task_id == tasks[1].id


def test_runtime_respects_locked_blocks_and_avoids_overlaps() -> None:
    runtime = _runtime()
    now = datetime.now(timezone.utc).replace(hour=8, minute=0, second=0, microsecond=0)
    tasks = [
        _task(
            title="Deep work",
            priority=TaskPriority.VERY_HIGH,
            duration=90,
            created_at=now - timedelta(days=2),
            deadline=now + timedelta(days=1),
        ),
        _task(
            title="Split-able admin",
            priority=TaskPriority.LOW,
            duration=120,
            created_at=now - timedelta(days=2),
            can_split=True,
            queue_order=0,
        ),
    ]
    locked_block = TimeBlock(
        id=uuid4(),
        task_id=None,
        start_time=now.replace(hour=9, minute=0),
        end_time=now.replace(hour=10, minute=0),
        kind=TimeBlockKind.BUFFER,
        auto_generated=False,
        locked=True,
    )

    result = runtime.build_schedule(
        tasks=tasks,
        locked_blocks=[locked_block],
        preserved_blocks=[],
        target_date=now.date(),
        horizon_days=1,
        now=now,
    )

    ordered = sorted(result.generated_blocks, key=lambda block: block.start_time)
    for left, right in zip(ordered, ordered[1:]):
        assert right.start_time >= left.end_time
    for block in ordered:
        assert not (block.start_time < locked_block.end_time and block.end_time > locked_block.start_time)


def test_runtime_prioritizes_higher_priority_task_without_manual_order() -> None:
    runtime = _runtime()
    now = datetime.now(timezone.utc).replace(hour=8, minute=0, second=0, microsecond=0)
    tasks = [
        _task(
            title="Low priority admin",
            priority=TaskPriority.LOW,
            duration=45,
            created_at=now - timedelta(days=1),
            queue_order=0,
        ),
        _task(
            title="High priority deadline",
            priority=TaskPriority.VERY_HIGH,
            duration=45,
            created_at=now - timedelta(days=3),
            deadline=now + timedelta(hours=6),
            queue_order=1,
        ),
    ]

    result = runtime.build_schedule(
        tasks=tasks,
        locked_blocks=[],
        preserved_blocks=[],
        target_date=now.date(),
        horizon_days=1,
        now=now,
    )

    task_blocks = [block for block in result.generated_blocks if block.kind == TimeBlockKind.TASK]
    assert task_blocks[0].task_id == tasks[1].id


def test_runtime_excludes_skipped_tasks_from_generated_schedule() -> None:
    runtime = _runtime()
    now = datetime.now(timezone.utc).replace(hour=8, minute=0, second=0, microsecond=0)
    skipped = _task(
        title="Skipped task",
        priority=TaskPriority.HIGH,
        duration=45,
        created_at=now - timedelta(days=1),
        status=TaskStatus.SKIPPED,
        today_order=0,
    )
    pending = _task(
        title="Pending task",
        priority=TaskPriority.MEDIUM,
        duration=45,
        created_at=now - timedelta(days=1),
        queue_order=0,
    )

    result = runtime.build_schedule(
        tasks=[skipped, pending],
        locked_blocks=[],
        preserved_blocks=[],
        target_date=now.date(),
        horizon_days=1,
        now=now,
    )

    scheduled_ids = {block.task_id for block in result.generated_blocks if block.kind == TimeBlockKind.TASK}
    assert pending.id in scheduled_ids
    assert skipped.id not in scheduled_ids
