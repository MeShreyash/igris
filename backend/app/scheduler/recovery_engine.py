from __future__ import annotations

from app.core.config import settings
from app.scheduler.models import RecoveryMode, RecoveryState, SchedulingContext


class RecoveryEngine:
    def evaluate(self, context: SchedulingContext) -> RecoveryState:
        profile = context.profile
        skip_count = sum(task.scheduling_metadata.skip_count for task in context.tasks)
        procrastination = sum(task.scheduling_metadata.procrastination_score for task in context.tasks)
        if (
            profile.average_daily_completion_rate < 0.35
            or skip_count >= settings.adaptive_recovery_skip_threshold
            or procrastination >= settings.adaptive_recovery_overflow_threshold
        ):
            return RecoveryState(
                mode=RecoveryMode.RECOVERY,
                reason="recovery_pressure",
                density_multiplier=0.6,
                easy_win_bias=0.35,
                deep_work_cap_minutes=90,
            )
        if profile.average_daily_completion_rate < 0.55 or skip_count >= max(settings.adaptive_recovery_skip_threshold - 1, 1):
            return RecoveryState(
                mode=RecoveryMode.LIGHT,
                reason="fragile_momentum",
                density_multiplier=0.8,
                easy_win_bias=0.15,
                deep_work_cap_minutes=150,
            )
        return RecoveryState()
