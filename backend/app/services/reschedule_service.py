from __future__ import annotations

from datetime import date, datetime, timezone

import asyncio
from uuid import UUID

from app.core.config import settings
from app.core.identity import SYSTEM_USER_ID
from app.core.exceptions import ServiceUnavailableError
from app.core.logging import get_logger
from app.models.enums import TaskStatus, TimeBlockKind
from app.repositories.task_repository import TaskRepository
from app.repositories.time_block_repository import TimeBlockRepository
from app.redis.client import RedisManager
from app.redis.keys import RedisKeys
from app.scheduler.runtime import AdaptiveScheduleRuntime
from app.schemas.reschedule import RescheduleResponse
from app.services.realtime_service import timeline_hub
from app.services.timeline_service import TimelineService

logger = get_logger(__name__)


class RescheduleService:
    def __init__(
        self,
        task_repository: TaskRepository,
        time_block_repository: TimeBlockRepository,
        adaptive_runtime: AdaptiveScheduleRuntime,
        timeline_service: TimelineService,
        redis_manager: RedisManager,
        redis_keys: RedisKeys,
    ) -> None:
        self.task_repository = task_repository
        self.time_block_repository = time_block_repository
        self.adaptive_runtime = adaptive_runtime
        self.timeline_service = timeline_service
        self.redis_manager = redis_manager
        self.redis_keys = redis_keys

    async def reschedule(
        self,
        *,
        target_date: date | None = None,
        horizon_days: int | None = None,
        trigger: str | None = None,
    ) -> RescheduleResponse:
        start_date = target_date or datetime.now(timezone.utc).date()
        total_days = horizon_days or settings.default_schedule_horizon_days
        days = [start_date.fromordinal(start_date.toordinal() + offset) for offset in range(total_days)]
        user_id = getattr(self.task_repository, "user_id", SYSTEM_USER_ID)
        lock_key = self.redis_keys.lock(
            "timeline-rebuild",
            f"{user_id}:{start_date.isoformat()}:{total_days}",
        )
        logger.info(
            "reschedule_started",
            extra={
                "context": {
                    "target_date": start_date.isoformat(),
                    "horizon_days": total_days,
                    "trigger": trigger or "unspecified",
                }
            },
        )
        async with self.redis_manager.lock(
            lock_key,
            ttl_seconds=settings.timeline_rebuild_lock_seconds,
        ):
            try:
                async with asyncio.timeout(settings.scheduler_timeout_seconds):
                    tasks = await self.task_repository.list_all()
                    locked_blocks = await self.time_block_repository.list_locked_for_dates(days)
                    preserved_blocks = await self._preserved_blocks(start_date)
                    await self.time_block_repository.delete_auto_generated_for_dates(
                        days,
                        preserve_ids=[block.id for block in preserved_blocks],
                    )
                    runtime_result = self.adaptive_runtime.build_schedule(
                        tasks=tasks,
                        locked_blocks=locked_blocks,
                        preserved_blocks=preserved_blocks,
                        target_date=start_date,
                        horizon_days=total_days,
                        now=datetime.now(timezone.utc),
                    )
                    self._sync_task_schedule_membership(
                        tasks=tasks,
                        generated_blocks=runtime_result.generated_blocks,
                        target_date=start_date,
                    )
                    await self.time_block_repository.create_many(runtime_result.generated_blocks)
                    schedules = [
                        await self.timeline_service.get_persisted_day_schedule(day)
                        for day in days
                    ]
                    await self.timeline_service.cache_schedules(schedules)
            except TimeoutError as exc:
                logger.exception("reschedule_timeout")
                raise ServiceUnavailableError(
                    "Scheduling timed out",
                    details={"target_date": start_date.isoformat(), "horizon_days": total_days},
                ) from exc
            except Exception as exc:
                logger.exception("reschedule_failed")
                raise ServiceUnavailableError(
                    "Scheduling failed",
                    details={"target_date": start_date.isoformat(), "horizon_days": total_days},
                ) from exc

        if schedules:
            payload = {
                    "type": "timeline.updated",
                    "schedule": schedules[0].model_dump(mode="json"),
                }
            try:
                await timeline_hub.broadcast(payload, user_id=user_id)
            except TypeError:
                await timeline_hub.broadcast(payload)
        logger.info(
            "reschedule_completed",
            extra={
                "context": {
                    "target_date": start_date.isoformat(),
                    "days": len(days),
                    "trigger": trigger or "unspecified",
                }
            },
        )
        return RescheduleResponse(message="Schedule rebuilt", schedules=schedules)

    def _sync_task_schedule_membership(
        self,
        *,
        tasks: list,
        generated_blocks: list,
        target_date: date,
    ) -> None:
        today_task_ids = self._ordered_day_task_ids(generated_blocks, target_date=target_date)
        scheduled_today = set(today_task_ids)
        queue_candidates = [
            task
            for task in tasks
            if task.status not in {TaskStatus.COMPLETED, TaskStatus.SKIPPED}
            and task.id not in scheduled_today
        ]
        queue_candidates.sort(
            key=lambda task: (
                0 if task.status == TaskStatus.IN_PROGRESS else 1,
                0 if task.today_order is not None else 1,
                task.queue_order if task.queue_order is not None else 10_000,
                int(task.priority),
                task.deadline or datetime.max.replace(tzinfo=timezone.utc),
                task.created_at,
                str(task.id),
            )
        )
        queue_order_map = {task.id: index for index, task in enumerate(queue_candidates)}
        today_order_map = {task_id: index for index, task_id in enumerate(today_task_ids)}

        for task in tasks:
            if task.status in {TaskStatus.COMPLETED, TaskStatus.SKIPPED}:
                task.today_order = None
                task.queue_order = None
                continue
            if task.id in today_order_map:
                task.today_order = today_order_map[task.id]
                task.queue_order = None
                continue
            task.today_order = None
            task.queue_order = queue_order_map.get(task.id, task.queue_order)

    @staticmethod
    def _ordered_day_task_ids(generated_blocks: list, *, target_date: date) -> list[UUID]:
        ordered: list[UUID] = []
        seen: set[UUID] = set()
        for block in sorted(generated_blocks, key=lambda item: (item.start_time, str(item.task_id or ""))):
            if (
                block.kind == TimeBlockKind.TASK
                and block.task_id is not None
                and block.start_time.date() == target_date
                and block.task_id not in seen
            ):
                seen.add(block.task_id)
                ordered.append(block.task_id)
        return ordered

    async def _preserved_blocks(self, target_date: date) -> list:
        if target_date != datetime.now(timezone.utc).date():
            return []
        current_blocks = await self.time_block_repository.list_for_date(target_date)
        now = datetime.now(timezone.utc)
        return [
            block
            for block in current_blocks
            if block.auto_generated and block.end_time <= now
        ]
