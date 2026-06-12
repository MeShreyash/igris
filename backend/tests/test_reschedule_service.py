from __future__ import annotations

import asyncio
from contextlib import asynccontextmanager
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
from app.schemas.timeline import DayScheduleRead, TimeBlockRead
from app.services import reschedule_service as reschedule_module
from app.services.reschedule_service import RescheduleService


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


class _FakeTaskRepository:
    def __init__(self, tasks: list[Task]) -> None:
        self._tasks = tasks

    async def list_all(self) -> list[Task]:
        return self._tasks


class _FakeTimeBlockRepository:
    def __init__(self, *, current_blocks: list[TimeBlock], locked_blocks: list[TimeBlock]) -> None:
        self.current_blocks = current_blocks
        self.locked_blocks = locked_blocks
        self.created_blocks: list[TimeBlock] = []
        self.preserved_ids: list = []

    async def list_locked_for_dates(self, dates) -> list[TimeBlock]:
        return [block for block in self.locked_blocks if block.start_time.date() in dates]

    async def list_for_date(self, target_date) -> list[TimeBlock]:
        return [block for block in self.current_blocks if block.start_time.date() == target_date] + [
            block for block in self.created_blocks if block.start_time.date() == target_date
        ]

    async def delete_auto_generated_for_dates(self, dates, *, preserve_ids=None) -> None:
        self.preserved_ids = list(preserve_ids or [])
        self.current_blocks = [
            block
            for block in self.current_blocks
            if not (
                block.start_time.date() in dates
                and block.auto_generated
                and not block.locked
                and block.id not in self.preserved_ids
            )
        ]

    async def create_many(self, blocks: list[TimeBlock]) -> list[TimeBlock]:
        for block in blocks:
            if block.id is None:
                block.id = uuid4()
        self.created_blocks.extend(blocks)
        return blocks


class _FakeTimelineService:
    def __init__(self, repository: _FakeTimeBlockRepository) -> None:
        self.repository = repository

    async def get_day_schedule(self, target_date) -> DayScheduleRead:
        return await self.get_persisted_day_schedule(target_date)

    async def get_persisted_day_schedule(self, target_date) -> DayScheduleRead:
        blocks = await self.repository.list_for_date(target_date)
        return DayScheduleRead(
            date=target_date,
            blocks=[
                TimeBlockRead(
                    id=block.id,
                    task_id=block.task_id,
                    start_time=block.start_time,
                    end_time=block.end_time,
                    kind=block.kind,
                    auto_generated=block.auto_generated,
                    locked=block.locked,
                )
                for block in sorted(blocks, key=lambda item: item.start_time)
            ],
        )

    async def cache_schedules(self, schedules: list[DayScheduleRead]) -> None:
        return None


class _FakeRedisManager:
    @asynccontextmanager
    async def lock(self, key: str, *, ttl_seconds: int):
        yield


class _FakeRedisKeys:
    def lock(self, scope: str, identifier: str) -> str:
        return f"{scope}:{identifier}"


def _task(now: datetime) -> Task:
    goal = Goal(id=uuid4(), name="Interviews", priority=1)
    return Task(
        id=uuid4(),
        title="System design practice",
        duration=60,
        priority=TaskPriority.HIGH,
        deadline=now + timedelta(days=1),
        created_at=now - timedelta(days=2),
        updated_at=now - timedelta(hours=1),
        energy_level=EnergyLevel.HIGH,
        is_fixed=False,
        can_split=False,
        buffer_time=15,
        status=TaskStatus.PENDING,
        goal=goal,
        goal_id=goal.id,
        reschedule_count=1,
        alarm_enabled=False,
    )


def test_reschedule_service_preserves_past_generated_blocks() -> None:
    now = datetime.now(timezone.utc).replace(second=0, microsecond=0)
    today = now.date()
    past_block = TimeBlock(
        id=uuid4(),
        task_id=None,
        start_time=now - timedelta(hours=2),
        end_time=now - timedelta(hours=1, minutes=15),
        kind=TimeBlockKind.BUFFER,
        auto_generated=True,
        locked=False,
    )
    locked_block = TimeBlock(
        id=uuid4(),
        task_id=None,
        start_time=now + timedelta(hours=1),
        end_time=now + timedelta(hours=2),
        kind=TimeBlockKind.BUFFER,
        auto_generated=False,
        locked=True,
    )
    task = _task(now)
    repository = _FakeTimeBlockRepository(
        current_blocks=[past_block],
        locked_blocks=[locked_block],
    )
    service = RescheduleService(
        task_repository=_FakeTaskRepository([task]),
        time_block_repository=repository,
        adaptive_runtime=_runtime(),
        timeline_service=_FakeTimelineService(repository),
        redis_manager=_FakeRedisManager(),
        redis_keys=_FakeRedisKeys(),
    )

    original_hub = reschedule_module.timeline_hub

    class _Hub:
        async def broadcast(self, payload) -> None:
            return None

    reschedule_module.timeline_hub = _Hub()
    try:
        response = asyncio.run(service.reschedule(target_date=today, horizon_days=1))
    finally:
        reschedule_module.timeline_hub = original_hub

    assert past_block.id in repository.preserved_ids
    assert response.schedules
    assert any(block.task_id == task.id for block in repository.created_blocks)


def test_reschedule_service_clears_today_order_for_unscheduled_tasks() -> None:
    now = datetime.now(timezone.utc).replace(hour=8, minute=0, second=0, microsecond=0)
    today = now.date()
    pinned_task = _task(now)
    pinned_task.today_order = 0
    pinned_task.queue_order = None
    queue_task = _task(now + timedelta(minutes=5))
    queue_task.today_order = None
    queue_task.queue_order = 0
    locked_block = TimeBlock(
        id=uuid4(),
        task_id=None,
        start_time=now.replace(hour=7, minute=0),
        end_time=now.replace(hour=22, minute=0),
        kind=TimeBlockKind.BUFFER,
        auto_generated=False,
        locked=True,
    )
    repository = _FakeTimeBlockRepository(
        current_blocks=[],
        locked_blocks=[locked_block],
    )
    service = RescheduleService(
        task_repository=_FakeTaskRepository([pinned_task, queue_task]),
        time_block_repository=repository,
        adaptive_runtime=_runtime(),
        timeline_service=_FakeTimelineService(repository),
        redis_manager=_FakeRedisManager(),
        redis_keys=_FakeRedisKeys(),
    )

    original_hub = reschedule_module.timeline_hub

    class _Hub:
        async def broadcast(self, payload) -> None:
            return None

    reschedule_module.timeline_hub = _Hub()
    try:
        response = asyncio.run(service.reschedule(target_date=today, horizon_days=1))
    finally:
        reschedule_module.timeline_hub = original_hub

    assert response.schedules
    assert not any(block.task_id == pinned_task.id for block in repository.created_blocks)
    assert pinned_task.today_order is None
    assert pinned_task.queue_order == 0
    assert queue_task.today_order is None
    assert queue_task.queue_order == 1
