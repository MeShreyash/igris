from __future__ import annotations

from dataclasses import dataclass
from datetime import timedelta

from app.scheduler.heuristics import SchedulingHeuristics
from app.scheduler.models import AdaptiveTask, FocusRequirement, FreeWindow, PlacementCandidate, SchedulingContext
from app.scheduler.workload_analyzer import WorkloadSnapshot


@dataclass(slots=True)
class PlacementDecision:
    candidate: PlacementCandidate | None
    deep_minutes_added: int
    total_minutes_added: int


class TaskPlacementEngine:
    def __init__(self, heuristics: SchedulingHeuristics) -> None:
        self.heuristics = heuristics

    def pick_best_candidate(
        self,
        *,
        task: AdaptiveTask,
        windows: list[FreeWindow],
        context: SchedulingContext,
        workload: WorkloadSnapshot,
        prior_task: AdaptiveTask | None,
        used_minutes: int,
        used_deep_minutes: int,
    ) -> PlacementDecision:
        best: PlacementCandidate | None = None
        for window in windows:
            min_minutes = min(task.estimated_duration, task.minimum_split_minutes)
            if window.duration_minutes < min_minutes:
                continue
            if task.focus_requirement == FocusRequirement.DEEP and used_deep_minutes >= workload.deep_work_cap_minutes:
                continue
            score = self.heuristics.score_task(
                task,
                context=context,
                prior_task=prior_task,
                window=window,
            )
            scheduled_minutes = task.estimated_duration
            split_minutes = None
            if window.duration_minutes < task.estimated_duration:
                if not task.can_split:
                    continue
                split_minutes = max(task.minimum_split_minutes, min(window.duration_minutes, task.estimated_duration))
                scheduled_minutes = split_minutes
            projected_used = used_minutes + scheduled_minutes + task.buffer_minutes
            if projected_used > workload.productive_cap_minutes:
                continue
            start_time = window.start_time
            end_time = start_time + timedelta(minutes=scheduled_minutes)
            candidate = PlacementCandidate(
                task=task,
                window=window,
                score=score,
                start_time=start_time,
                end_time=end_time,
                split_minutes=split_minutes,
            )
            if best is None or candidate.score.total > best.score.total:
                best = candidate

        if best is None:
            return PlacementDecision(candidate=None, deep_minutes_added=0, total_minutes_added=0)

        scheduled_minutes = best.split_minutes or task.estimated_duration
        return PlacementDecision(
            candidate=best,
            deep_minutes_added=scheduled_minutes if task.focus_requirement == FocusRequirement.DEEP else 0,
            total_minutes_added=scheduled_minutes + task.buffer_minutes,
        )

    @staticmethod
    def consume_window(
        *,
        windows: list[FreeWindow],
        source_window: FreeWindow,
        start_time,
        end_time,
        buffer_minutes: int,
    ) -> None:
        windows.remove(source_window)
        remainder_start = end_time + timedelta(minutes=buffer_minutes)
        if source_window.start_time < start_time:
            windows.append(source_window.model_copy(update={"end_time": start_time}))
        if remainder_start < source_window.end_time:
            windows.append(source_window.model_copy(update={"start_time": remainder_start}))
        windows.sort(key=lambda item: item.start_time)
