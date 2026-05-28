from __future__ import annotations

from dataclasses import dataclass

from app.core.config import settings
from app.scheduler.models import FocusRequirement, FreeWindow, RecoveryMode, SchedulingContext


@dataclass(frozen=True, slots=True)
class WorkloadSnapshot:
    available_minutes: int
    productive_cap_minutes: int
    deep_work_cap_minutes: int
    slack_minutes: int
    density_multiplier: float
    fragmentation_score: float
    skip_pressure: float


class WorkloadAnalyzer:
    def analyze(
        self,
        *,
        context: SchedulingContext,
        windows: list[FreeWindow],
    ) -> WorkloadSnapshot:
        available_minutes = sum(window.duration_minutes for window in windows)
        recovery_state = context.recovery_state
        density_cap = settings.adaptive_daily_workload_density_cap * recovery_state.density_multiplier
        productive_cap_minutes = min(
            int(available_minutes * density_cap),
            settings.max_productive_minutes_per_day,
        )
        deep_work_cap_minutes = (
            recovery_state.deep_work_cap_minutes
            or settings.adaptive_default_deep_work_cap_minutes
        )
        slack_minutes = min(settings.adaptive_slack_minutes, max(available_minutes // 8, 10))
        fragmentation_score = self._fragmentation_score(windows)
        skip_pressure = self._skip_pressure(context)
        return WorkloadSnapshot(
            available_minutes=available_minutes,
            productive_cap_minutes=max(productive_cap_minutes - slack_minutes, 0),
            deep_work_cap_minutes=deep_work_cap_minutes,
            slack_minutes=slack_minutes,
            density_multiplier=recovery_state.density_multiplier,
            fragmentation_score=fragmentation_score,
            skip_pressure=skip_pressure,
        )

    @staticmethod
    def deep_work_minutes_for_context(context: SchedulingContext) -> int:
        return sum(
            task.estimated_duration
            for task in context.tasks
            if task.focus_requirement == FocusRequirement.DEEP
        )

    def is_recovery_pressure_high(self, context: SchedulingContext) -> bool:
        return (
            context.recovery_state.mode == RecoveryMode.RECOVERY
            or self._skip_pressure(context) >= 0.6
        )

    @staticmethod
    def _fragmentation_score(windows: list[FreeWindow]) -> float:
        if not windows:
            return 1.0
        fragmented = sum(1 for window in windows if window.duration_minutes < 45)
        return min(fragmented / len(windows), 1.0)

    @staticmethod
    def _skip_pressure(context: SchedulingContext) -> float:
        if not context.tasks:
            return 0.0
        total_skip_count = sum(task.scheduling_metadata.skip_count for task in context.tasks)
        return min(total_skip_count / max(len(context.tasks) * 3, 1), 1.0)
