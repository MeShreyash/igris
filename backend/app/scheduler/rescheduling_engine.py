from __future__ import annotations

from uuid import UUID

from app.scheduler.models import RescheduleRequest, SchedulingContext, TimelineResult
from app.scheduler.orchestrator import AdaptiveSchedulingOrchestrator


class ReschedulingEngine:
    def __init__(self, orchestrator: AdaptiveSchedulingOrchestrator) -> None:
        self.orchestrator = orchestrator

    def rebuild_locally(
        self,
        *,
        request: RescheduleRequest,
        current_timeline: TimelineResult,
        context: SchedulingContext,
    ) -> TimelineResult:
        preserve_ids = set(request.preserve_block_ids)
        affected_tasks = set(request.affected_task_ids)

        preserved_blocks = [
            block
            for block in current_timeline.scheduled_blocks
            if block.id in preserve_ids or (block.task_id is not None and block.task_id not in affected_tasks)
        ]

        remaining_tasks = [
            task
            for task in context.tasks
            if task.id in affected_tasks or task.id not in {block.task_id for block in preserved_blocks if block.task_id}
        ]

        rebuilt = self.orchestrator.build_timeline(
            context=context.model_copy(update={"tasks": remaining_tasks}),
        )
        rebuilt.scheduled_blocks = sorted(
            preserved_blocks + rebuilt.scheduled_blocks,
            key=lambda block: block.start_time,
        )
        return rebuilt
