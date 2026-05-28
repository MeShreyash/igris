from __future__ import annotations

from datetime import timedelta

from app.core.config import settings
from app.scheduler.models import AdaptiveTask, OverflowItem, OverflowType, SchedulingContext


class OverflowEngine:
    def classify(self, task: AdaptiveTask, context: SchedulingContext, *, reason: str) -> OverflowItem:
        if task.deadline is not None and (
            task.deadline - context.now
        ) <= timedelta(hours=settings.adaptive_overflow_critical_deadline_hours):
            overflow_type = OverflowType.CRITICAL
        elif task.priority <= 2 or task.scheduling_metadata.goal_importance >= settings.adaptive_overflow_spill_threshold:
            overflow_type = OverflowType.FLEXIBLE
        else:
            overflow_type = OverflowType.BACKLOG
        return OverflowItem(
            task=task,
            overflow_type=overflow_type,
            reason=reason,
            recommended_date=context.now.date() + timedelta(days=1 if overflow_type != OverflowType.CRITICAL else 0),
        )
