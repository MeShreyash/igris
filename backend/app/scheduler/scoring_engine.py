from __future__ import annotations

import math
from dataclasses import dataclass
from datetime import datetime, timezone

from app.core.config import settings
from app.domain.task import Task


@dataclass(slots=True)
class ScoreSnapshot:
    score: float
    priority_score: float
    urgency_score: float
    deadline_score: float
    age_penalty: float


class TaskScoringEngine:
    def score(self, task: Task, *, now: datetime | None = None) -> ScoreSnapshot:
        reference = now or datetime.now(timezone.utc)
        priority_score = 5 - int(task.priority)
        urgency_score = 0.0
        deadline_score = 0.0

        if task.deadline is not None:
            remaining = (task.deadline - reference).total_seconds()
            total = max((task.deadline - task.created_at).total_seconds(), 1.0)
            if remaining <= 0:
                urgency_score = 1.0
                deadline_score = 1.0
            else:
                urgency_score = math.exp(-3.0 * max(remaining / total, 0.0))
                deadline_days = remaining / 86400.0
                deadline_score = 1.0 / (
                    1.0 + math.exp(deadline_days - settings.deadline_soft_threshold_days)
                )

        task_age_hours = max((reference - task.created_at).total_seconds() / 3600.0, 0.0)
        age_penalty = math.log(1.0 + task_age_hours)
        final_score = (
            (settings.priority_weight * priority_score)
            + (settings.urgency_weight * urgency_score * 10.0)
            + (settings.deadline_weight * deadline_score * 10.0)
            - (settings.age_penalty_weight * age_penalty)
        )
        return ScoreSnapshot(
            score=round(final_score, 4),
            priority_score=round(priority_score, 4),
            urgency_score=round(urgency_score, 4),
            deadline_score=round(deadline_score, 4),
            age_penalty=round(age_penalty, 4),
        )
