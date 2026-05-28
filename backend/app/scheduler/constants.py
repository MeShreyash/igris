from __future__ import annotations

from dataclasses import dataclass

from app.core.config import settings


@dataclass(frozen=True, slots=True)
class SchedulingWeights:
    priority_weight: float = 0.24
    urgency_weight: float = 0.18
    execution_probability_weight: float = 0.18
    energy_alignment_weight: float = 0.12
    focus_alignment_weight: float = 0.09
    goal_importance_weight: float = 0.08
    consistency_boost_weight: float = 0.06
    fatigue_cost_weight: float = 0.03
    context_switch_penalty_weight: float = 0.02


DEFAULT_SCHEDULING_WEIGHTS = SchedulingWeights()


def build_scheduling_weights() -> SchedulingWeights:
    return SchedulingWeights(
        priority_weight=settings.adaptive_priority_weight,
        urgency_weight=settings.adaptive_urgency_weight,
        execution_probability_weight=settings.adaptive_completion_likelihood_weight,
        energy_alignment_weight=settings.adaptive_energy_alignment_weight,
        focus_alignment_weight=settings.adaptive_focus_alignment_weight,
        goal_importance_weight=settings.adaptive_goal_importance_weight,
        consistency_boost_weight=settings.adaptive_consistency_boost_weight,
        fatigue_cost_weight=settings.adaptive_fatigue_penalty_weight,
        context_switch_penalty_weight=settings.adaptive_context_switch_penalty_weight,
    )
