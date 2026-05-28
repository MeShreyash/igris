from __future__ import annotations

from app.goal_breakdown.models import AdaptiveTask, GoalInput, PlanningMetadata


class ProgressiveDifficultyEngine:
    def task_duration(self, stage: int, metadata: PlanningMetadata) -> int:
        base = 25 if metadata.current_skill_level < 0.3 else 35
        intensity_bonus = int(metadata.preferred_intensity * 20)
        duration = base + ((stage - 1) * 10) + intensity_bonus
        return min(max(duration, 20), 90)

    def confidence_for_stage(self, stage: int, metadata: PlanningMetadata) -> float:
        consistency = (
            sum(1 for value in metadata.completion_history[-7:] if value) / max(len(metadata.completion_history[-7:]), 1)
            if metadata.completion_history
            else 0.6
        )
        return max(0.35, min(0.55 + (consistency * 0.2) - (stage * 0.03), 0.95))

    def quick_win_bias(self, stage: int, metadata: PlanningMetadata) -> float:
        if stage == 1 or metadata.burnout_risk > 0.6:
            return 0.8
        return max(0.2, 0.6 - (stage * 0.08))
