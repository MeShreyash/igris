from __future__ import annotations

import math
from dataclasses import dataclass
from datetime import datetime, timezone

from app.core.config import settings
from app.models.task import Task


@dataclass(slots=True)
class ScoreBreakdown:
    score: float
    urgency_score: float
    deadline_score: float
    age_penalty: float


class ScoringEngine:
    def score_task(self, task: Task, now: datetime | None = None) -> ScoreBreakdown:
        reference = now or datetime.now(timezone.utc)
        priority_score = 5 - int(task.priority)
        urgency_score = 0.0
        deadline_score = 0.0

        if task.deadline is not None:
            remaining_seconds = (task.deadline - reference).total_seconds()
            total_seconds = max((task.deadline - task.created_at).total_seconds(), 1.0)
            if remaining_seconds <= 0:
                urgency_score = 1.0
                deadline_score = 1.0
            else:
                remaining_ratio = max(min(remaining_seconds / total_seconds, 1.0), 0.0)
                urgency_score = math.exp(-3.0 * remaining_ratio)
                remaining_days = remaining_seconds / 86400.0
                deadline_score = 1.0 / (
                    1.0 + math.exp(remaining_days - settings.deadline_soft_threshold_days)
                )

        task_age_hours = max((reference - task.created_at).total_seconds() / 3600.0, 0.0)
        age_penalty = math.log1p(task_age_hours)

        score = (
            settings.priority_weight * priority_score
            + settings.urgency_weight * urgency_score * 10.0
            + settings.deadline_weight * deadline_score * 10.0
            - settings.age_penalty_weight * age_penalty
        )
        return ScoreBreakdown(
            score=round(score, 4),
            urgency_score=round(urgency_score, 4),
            deadline_score=round(deadline_score, 4),
            age_penalty=round(age_penalty, 4),
        )
