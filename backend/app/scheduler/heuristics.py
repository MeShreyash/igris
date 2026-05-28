from __future__ import annotations

from collections import defaultdict
from datetime import datetime, timedelta, timezone
from math import exp

from app.scheduler.models import (
    AdaptiveTask,
    FocusRequirement,
    FreeWindow,
    PlacementScore,
    ProductivityZone,
    SchedulingContext,
)
from app.scheduler.constants import DEFAULT_SCHEDULING_WEIGHTS, SchedulingWeights


class SchedulingHeuristics:
    def __init__(self, weights: SchedulingWeights = DEFAULT_SCHEDULING_WEIGHTS) -> None:
        self.weights = weights

    def score_task(
        self,
        task: AdaptiveTask,
        *,
        context: SchedulingContext,
        prior_task: AdaptiveTask | None = None,
        window: FreeWindow | None = None,
    ) -> PlacementScore:
        priority = self._normalize_priority(task)
        urgency = self._urgency(task, context.now)
        execution_probability = self._execution_probability(task, context)
        energy_alignment = self._energy_alignment(task, window)
        focus_alignment = self._focus_alignment(task, window, context)
        goal_importance = task.scheduling_metadata.goal_importance
        consistency = self._consistency_boost(task)
        fatigue = self._fatigue_cost(task, context, window)
        switch_penalty = self._context_switch_penalty(task, prior_task)

        total = (
            self.weights.priority_weight * priority
            + self.weights.urgency_weight * urgency
            + self.weights.execution_probability_weight * execution_probability
            + self.weights.energy_alignment_weight * energy_alignment
            + self.weights.focus_alignment_weight * focus_alignment
            + self.weights.goal_importance_weight * goal_importance
            + self.weights.consistency_boost_weight * consistency
            - self.weights.fatigue_cost_weight * fatigue
            - self.weights.context_switch_penalty_weight * switch_penalty
        )
        return PlacementScore(
            total=round(total, 6),
            priority_component=priority,
            urgency_component=urgency,
            execution_probability_component=execution_probability,
            energy_alignment_component=energy_alignment,
            focus_alignment_component=focus_alignment,
            goal_importance_component=goal_importance,
            consistency_component=consistency,
            fatigue_component=fatigue,
            context_switch_penalty=switch_penalty,
        )

    def group_by_context(self, tasks: list[AdaptiveTask]) -> dict[str, list[AdaptiveTask]]:
        groups: dict[str, list[AdaptiveTask]] = defaultdict(list)
        for task in tasks:
            context_key = task.scheduling_metadata.context_key or "|".join(sorted(task.tags)) or "general"
            groups[context_key].append(task)
        return groups

    @staticmethod
    def _normalize_priority(task: AdaptiveTask) -> float:
        return max(0.0, min((5 - int(task.priority)) / 4.0, 1.0))

    @staticmethod
    def _urgency(task: AdaptiveTask, now: datetime) -> float:
        if task.deadline is None:
            return 0.2
        total = max((task.deadline - task.created_at).total_seconds(), 1.0)
        remaining = (task.deadline - now).total_seconds()
        if remaining <= 0:
            return 1.0
        return max(0.0, min(exp(-3.0 * (remaining / total)), 1.0))

    def _execution_probability(self, task: AdaptiveTask, context: SchedulingContext) -> float:
        history = task.completion_history[-8:]
        historical = (
            (sum(1 for item in history if item) / len(history))
            if history
            else context.profile.average_daily_completion_rate
        )
        confidence = task.scheduling_metadata.completion_confidence
        procrastination_drag = min(task.scheduling_metadata.procrastination_score, 1.0) * 0.3
        return max(0.05, min(((historical * 0.6) + (confidence * 0.4)) - procrastination_drag, 1.0))

    @staticmethod
    def _energy_alignment(task: AdaptiveTask, window: FreeWindow | None) -> float:
        if window is None:
            return 0.5
        if task.energy_level_required.name == "HIGH":
            return 1.0 if window.zone == ProductivityZone.PEAK else 0.45
        if task.energy_level_required.name == "MEDIUM":
            return 1.0 if window.zone in {ProductivityZone.PEAK, ProductivityZone.STEADY} else 0.55
        return 1.0 if window.zone != ProductivityZone.PEAK else 0.75

    @staticmethod
    def _focus_alignment(task: AdaptiveTask, window: FreeWindow | None, context: SchedulingContext) -> float:
        if window is None:
            return 0.5
        if task.focus_requirement == FocusRequirement.DEEP:
            if window.zone != ProductivityZone.PEAK:
                return 0.2
            if window.duration_minutes < min(task.estimated_duration, context.profile.deep_work_tolerance_minutes):
                return 0.35
            return 1.0
        if task.focus_requirement == FocusRequirement.MODERATE:
            return 0.9 if window.zone != ProductivityZone.RECOVERY else 0.55
        return 0.95

    @staticmethod
    def _consistency_boost(task: AdaptiveTask) -> float:
        base = task.scheduling_metadata.consistency_boost
        if task.scheduling_metadata.skip_count >= 3:
            return max(base - 0.2, 0.0)
        return min(base + 0.1, 1.0)

    @staticmethod
    def _fatigue_cost(task: AdaptiveTask, context: SchedulingContext, window: FreeWindow | None) -> float:
        zone_penalty = 0.0
        if window is not None and window.zone == ProductivityZone.RECOVERY and task.focus_requirement == FocusRequirement.DEEP:
            zone_penalty = 0.6
        recovery_penalty = 0.25 if context.recovery_state.mode.name != "NORMAL" and task.focus_requirement == FocusRequirement.DEEP else 0.0
        return min(task.scheduling_metadata.fatigue_cost + zone_penalty + recovery_penalty, 1.0)

    @staticmethod
    def _context_switch_penalty(task: AdaptiveTask, prior_task: AdaptiveTask | None) -> float:
        if prior_task is None:
            return 0.0
        left = prior_task.scheduling_metadata.context_key or ",".join(sorted(prior_task.tags))
        right = task.scheduling_metadata.context_key or ",".join(sorted(task.tags))
        if not left or not right:
            return 0.2
        return 0.0 if left == right else 1.0
