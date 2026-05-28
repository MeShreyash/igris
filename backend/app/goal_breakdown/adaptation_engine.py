from __future__ import annotations

from app.goal_breakdown.models import GoalPlan


class AdaptivePlanningEngine:
    def adapt(self, plan: GoalPlan) -> GoalPlan:
        profile = plan.planning_profile
        if profile.burnout_risk > 0.7:
            for task in plan.tasks:
                task.estimated_duration = min(task.estimated_duration, 35)
                task.execution_confidence = min(task.execution_confidence + 0.05, 1.0)
            plan.adaptation_notes.append("Reduced task size due to elevated burnout risk.")

        if profile.consistency_score < 0.45:
            for task in plan.tasks[: max(2, len(plan.tasks) // 3)]:
                task.quick_win = True
                task.execution_confidence = min(task.execution_confidence + 0.08, 1.0)
            plan.adaptation_notes.append("Front-loaded easier wins to rebuild momentum.")

        if profile.avoidance_pattern_score > 0.6:
            for task in plan.tasks:
                if task.focus_requirement.name == "DEEP":
                    task.estimated_duration = max(25, task.estimated_duration - 10)
            plan.adaptation_notes.append("Compressed heavier tasks because avoidance risk is high.")
        return plan
