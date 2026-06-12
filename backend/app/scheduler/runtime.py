from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime, timedelta, timezone
from uuid import UUID

from app.models.task import Task
from app.models.time_block import TimeBlock
from app.scheduler.models import AdaptiveTask, FixedEvent, PlacementCandidate, ScheduledBlock, SchedulingContext
from app.scheduler.orchestrator import AdaptiveSchedulingOrchestrator
from app.scheduler.sqlalchemy_bridge import SqlAlchemySchedulingBridge
from app.scheduler.task_placement_engine import TaskPlacementEngine
from app.scheduler.time_block_manager import TimeBlockManager
from app.scheduler.timeline_builder import TimelineBuilder
from app.scheduler.workload_analyzer import WorkloadAnalyzer


@dataclass(slots=True)
class RuntimeScheduleResult:
    generated_blocks: list[TimeBlock]
    overflow_count: int
    overflow_task_ids: list[UUID]


class AdaptiveScheduleRuntime:
    def __init__(
        self,
        *,
        bridge: SqlAlchemySchedulingBridge,
        orchestrator: AdaptiveSchedulingOrchestrator,
        timeline_builder: TimelineBuilder,
        workload_analyzer: WorkloadAnalyzer,
        placement_engine: TaskPlacementEngine,
        time_block_manager: TimeBlockManager,
    ) -> None:
        self.bridge = bridge
        self.orchestrator = orchestrator
        self.timeline_builder = timeline_builder
        self.workload_analyzer = workload_analyzer
        self.placement_engine = placement_engine
        self.time_block_manager = time_block_manager

    def build_schedule(
        self,
        *,
        tasks: list[Task],
        locked_blocks: list[TimeBlock],
        preserved_blocks: list[TimeBlock],
        target_date: date,
        horizon_days: int,
        now: datetime | None = None,
    ) -> RuntimeScheduleResult:
        reference = now or datetime.now(timezone.utc)
        if not tasks:
            return RuntimeScheduleResult(generated_blocks=[], overflow_count=0, overflow_task_ids=[])
        adaptive_tasks = [
            self.bridge.to_adaptive_task(task)
            for task in tasks
            if task.status.name not in {"COMPLETED", "SKIPPED"} and task.duration > 0
        ]
        if not adaptive_tasks:
            return RuntimeScheduleResult(generated_blocks=[], overflow_count=0, overflow_task_ids=[])
        task_lookup = {task.id: task for task in adaptive_tasks}
        fixed_lookup = self._fixed_events_by_day(locked_blocks, preserved_blocks)
        profile = self.bridge.build_profile(tasks)
        generated_scheduled_blocks: list[ScheduledBlock] = []
        overflow_count = 0
        overflow_task_ids: list[UUID] = []
        remaining_tasks = adaptive_tasks

        for offset in range(horizon_days):
            day = target_date + timedelta(days=offset)
            day_fixed_events = list(fixed_lookup.get(day, []))
            day_now = self.bridge.synthetic_now(day, now=reference)

            pinned_tasks = []
            backlog_tasks = []
            for task in remaining_tasks:
                original_task = task_lookup[task.id]
                if offset == 0 and (
                    original_task.scheduling_metadata.source == "today_pin"
                    or original_task.status.name == "IN_PROGRESS"
                ):
                    pinned_tasks.append(task)
                else:
                    backlog_tasks.append(task)

            pinned_blocks, pinned_overflow, pinned_residual = self._schedule_explicit_tasks(
                tasks=sorted(
                    pinned_tasks,
                    key=lambda item: (
                        0 if item.status.name == "IN_PROGRESS" else 1,
                        next(
                            (
                                model.today_order
                                for model in tasks
                                if model.id == item.id and model.today_order is not None
                            ),
                            10_000,
                        ),
                        int(item.priority),
                        item.created_at,
                        str(item.id),
                    ),
                ),
                profile=profile,
                fixed_events=day_fixed_events,
                day_now=day_now,
            )
            generated_scheduled_blocks.extend(pinned_blocks)
            overflow_count += pinned_overflow
            overflow_task_ids.extend(task.id for task in pinned_residual)

            if pinned_blocks:
                day_fixed_events.extend(self._scheduled_blocks_to_fixed_events(pinned_blocks))

            day_context = SchedulingContext(
                tasks=backlog_tasks,
                fixed_events=day_fixed_events,
                profile=profile,
                now=day_now,
            )
            day_result = self.orchestrator.build_timeline(context=day_context)
            generated_scheduled_blocks.extend(day_result.scheduled_blocks)
            overflow_count += len(day_result.overflow_items)
            overflow_task_ids.extend(item.task.id for item in day_result.overflow_items)

            consumed_ids = {block.task_id for block in day_result.scheduled_blocks if block.task_id is not None}
            consumed_ids.update(block.task_id for block in pinned_blocks if block.task_id is not None)

            residual_tasks = self._residual_tasks_for_day(
                consumed_ids=consumed_ids,
                scheduled_blocks=pinned_blocks + day_result.scheduled_blocks,
                task_lookup=task_lookup,
            )
            remaining_tasks = [
                task for task in remaining_tasks
                if task.id not in consumed_ids
            ] + residual_tasks + pinned_residual

        generated_blocks = self.time_block_manager.to_persisted_blocks(
            scheduled_blocks=generated_scheduled_blocks,
            locked_blocks=locked_blocks,
            preserved_blocks=preserved_blocks,
        )
        return RuntimeScheduleResult(
            generated_blocks=generated_blocks,
            overflow_count=overflow_count,
            overflow_task_ids=list(dict.fromkeys(overflow_task_ids)),
        )

    def _schedule_explicit_tasks(
        self,
        *,
        tasks: list[AdaptiveTask],
        profile,
        fixed_events: list[FixedEvent],
        day_now: datetime,
    ) -> tuple[list[ScheduledBlock], int, list[AdaptiveTask]]:
        if not tasks:
            return [], 0, []
        context = SchedulingContext(
            tasks=tasks,
            fixed_events=fixed_events,
            profile=profile,
            now=day_now,
        )
        recovery_context = context.model_copy(
            update={"recovery_state": self.orchestrator.recovery_engine.evaluate(context)}
        )
        windows = self.timeline_builder.build_free_windows(
            day=day_now.date(),
            fixed_events=fixed_events,
            context=recovery_context,
        )
        workload = self.workload_analyzer.analyze(context=recovery_context, windows=windows)
        scheduled_blocks: list[ScheduledBlock] = []
        residual_tasks: list[AdaptiveTask] = []
        overflow_count = 0
        used_minutes = 0
        used_deep_minutes = 0
        prior_task: AdaptiveTask | None = None
        for task in tasks:
            decision = self.placement_engine.pick_best_candidate(
                task=task,
                windows=windows,
                context=recovery_context,
                workload=workload,
                prior_task=prior_task,
                used_minutes=used_minutes,
                used_deep_minutes=used_deep_minutes,
            )
            candidate = decision.candidate
            if candidate is None:
                overflow_count += 1
                residual_tasks.append(task.model_copy(update={"scheduling_metadata": task.scheduling_metadata.model_copy(update={"source": "queue"})}))
                continue
            scheduled_blocks.append(self._candidate_to_block(candidate))
            self.placement_engine.consume_window(
                windows=windows,
                source_window=candidate.window,
                start_time=candidate.start_time,
                end_time=candidate.end_time,
                buffer_minutes=task.buffer_minutes,
            )
            used_minutes += decision.total_minutes_added
            used_deep_minutes += decision.deep_minutes_added
            prior_task = task
            if candidate.split_minutes is not None and candidate.split_minutes < task.estimated_duration:
                residual_tasks.append(
                    task.model_copy(
                        update={
                            "estimated_duration": task.estimated_duration - candidate.split_minutes,
                            "scheduling_metadata": task.scheduling_metadata.model_copy(update={"source": "queue"}),
                        }
                    )
                )
        return scheduled_blocks, overflow_count, residual_tasks

    @staticmethod
    def _candidate_to_block(candidate: PlacementCandidate) -> ScheduledBlock:
        return ScheduledBlock(
            task_id=candidate.task.id,
            title=candidate.task.title,
            start_time=candidate.start_time,
            end_time=candidate.end_time,
            zone=candidate.window.zone,
            block_type="TASK",
            tags=candidate.task.tags,
            metadata={
                "score": candidate.score.total,
                "split_minutes": candidate.split_minutes,
                "focus_requirement": candidate.task.focus_requirement,
                "buffer_minutes": candidate.task.buffer_minutes,
            },
        )

    @staticmethod
    def _scheduled_blocks_to_fixed_events(blocks: list[ScheduledBlock]) -> list[FixedEvent]:
        return [
            FixedEvent(
                id=block.id,
                title=block.title,
                start_time=block.start_time,
                end_time=block.end_time + timedelta(minutes=int(block.metadata.get("buffer_minutes", 0))),
            )
            for block in blocks
        ]

    @staticmethod
    def _fixed_events_by_day(
        locked_blocks: list[TimeBlock],
        preserved_blocks: list[TimeBlock],
    ) -> dict[date, list[FixedEvent]]:
        bridge = SqlAlchemySchedulingBridge()
        by_day: dict[date, list[FixedEvent]] = {}
        for day_block in bridge.to_fixed_events([*locked_blocks, *preserved_blocks]):
            by_day.setdefault(day_block.start_time.date(), []).append(day_block)
        return by_day

    @staticmethod
    def _residual_tasks_for_day(
        *,
        consumed_ids: set[UUID],
        scheduled_blocks: list[ScheduledBlock],
        task_lookup: dict[UUID, AdaptiveTask],
    ) -> list[AdaptiveTask]:
        residuals: list[AdaptiveTask] = []
        by_task = {block.task_id: block for block in scheduled_blocks if block.task_id is not None}
        for task_id in consumed_ids:
            block = by_task.get(task_id)
            task = task_lookup.get(task_id)
            if block is None or task is None:
                continue
            split_minutes = block.metadata.get("split_minutes")
            if split_minutes is None:
                continue
            if split_minutes >= task.estimated_duration:
                continue
            residuals.append(
                task.model_copy(
                    update={
                        "estimated_duration": task.estimated_duration - split_minutes,
                        "scheduling_metadata": task.scheduling_metadata.model_copy(update={"source": "queue"}),
                    }
                )
            )
        return residuals
