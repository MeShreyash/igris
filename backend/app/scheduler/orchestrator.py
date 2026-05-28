from __future__ import annotations

from app.scheduler.heuristics import SchedulingHeuristics
from app.scheduler.models import (
    AdaptiveTask,
    FixedEvent,
    ScheduledBlock,
    SchedulingContext,
    TimelineResult,
)
from app.scheduler.overflow_engine import OverflowEngine
from app.scheduler.recovery_engine import RecoveryEngine
from app.scheduler.task_placement_engine import TaskPlacementEngine
from app.scheduler.timeline_builder import TimelineBuilder
from app.scheduler.workload_analyzer import WorkloadAnalyzer


class AdaptiveSchedulingOrchestrator:
    def __init__(
        self,
        heuristics: SchedulingHeuristics,
        overflow_engine: OverflowEngine,
        recovery_engine: RecoveryEngine,
        workload_analyzer: WorkloadAnalyzer | None = None,
        timeline_builder: TimelineBuilder | None = None,
        task_placement_engine: TaskPlacementEngine | None = None,
    ) -> None:
        self.heuristics = heuristics
        self.overflow_engine = overflow_engine
        self.recovery_engine = recovery_engine
        self.workload_analyzer = workload_analyzer or WorkloadAnalyzer()
        self.timeline_builder = timeline_builder or TimelineBuilder()
        self.task_placement_engine = task_placement_engine or TaskPlacementEngine(heuristics)

    def build_timeline(self, *, context: SchedulingContext) -> TimelineResult:
        recovery_state = self.recovery_engine.evaluate(context)
        local_context = context.model_copy(update={"recovery_state": recovery_state})
        free_windows = self.timeline_builder.build_free_windows(
            day=local_context.now.date(),
            fixed_events=local_context.fixed_events,
            context=local_context,
        )
        workload = self.workload_analyzer.analyze(
            context=local_context,
            windows=free_windows,
        )
        tasks = self._prepare_tasks(local_context)

        scheduled_blocks: list[ScheduledBlock] = []
        overflow = []
        prior_task: AdaptiveTask | None = None
        used_minutes = 0
        focus_minutes = 0

        for task in tasks:
            decision = self.task_placement_engine.pick_best_candidate(
                task=task,
                windows=free_windows,
                context=local_context,
                workload=workload,
                prior_task=prior_task,
                used_minutes=used_minutes,
                used_deep_minutes=focus_minutes,
            )
            candidate = decision.candidate
            if candidate is None:
                overflow.append(self.overflow_engine.classify(task, local_context, reason="no_feasible_window"))
                continue

            block = ScheduledBlock(
                task_id=task.id,
                title=task.title,
                start_time=candidate.start_time,
                end_time=candidate.end_time,
                zone=candidate.window.zone,
                block_type="TASK",
                tags=task.tags,
                metadata={
                    "score": candidate.score.total,
                    "split_minutes": candidate.split_minutes,
                    "focus_requirement": task.focus_requirement,
                    "buffer_minutes": task.buffer_minutes,
                },
            )
            scheduled_blocks.append(block)
            self.task_placement_engine.consume_window(
                windows=free_windows,
                source_window=candidate.window,
                start_time=candidate.start_time,
                end_time=candidate.end_time,
                buffer_minutes=task.buffer_minutes,
            )
            used_minutes += decision.total_minutes_added
            focus_minutes += decision.deep_minutes_added
            prior_task = task

        date_value = local_context.now.date()
        confidence = 0.0 if not tasks else max(0.15, 1.0 - (len(overflow) / len(tasks)))
        return TimelineResult(
            date=date_value,
            scheduled_blocks=sorted(scheduled_blocks, key=lambda block: block.start_time),
            overflow_items=overflow,
            workload_minutes=used_minutes,
            focus_minutes=focus_minutes,
            confidence_score=round(confidence, 4),
            recovery_state=recovery_state,
        )

    def _prepare_tasks(self, context: SchedulingContext) -> list[AdaptiveTask]:
        grouped = self.heuristics.group_by_context(context.tasks)
        ordered_groups = sorted(
            grouped.values(),
            key=lambda tasks: max(
                self.heuristics.score_task(task, context=context).total for task in tasks
            ),
            reverse=True,
        )
        prioritized: list[AdaptiveTask] = []
        for group in ordered_groups:
            scored = [
                (task, self.heuristics.score_task(task, context=context))
                for task in group
            ]
            scored.sort(
                key=lambda item: (
                    item[1].total,
                    -item[0].estimated_duration * context.recovery_state.easy_win_bias,
                ),
                reverse=True,
            )
            prioritized.extend(task for task, _ in scored)
        deduped = []
        seen = set()
        for task in prioritized:
            if task.id in seen:
                continue
            seen.add(task.id)
            deduped.append(task)
        return deduped
