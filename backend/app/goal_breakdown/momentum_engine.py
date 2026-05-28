from __future__ import annotations

from app.goal_breakdown.models import ActionTask, GoalPlan


class BehavioralMomentumEngine:
    def shape(self, plan: GoalPlan) -> GoalPlan:
        quick_wins = [task for task in plan.tasks if task.quick_win]
        if not quick_wins and plan.tasks:
            plan.tasks[0].quick_win = True
            plan.tasks[0].execution_confidence = min(plan.tasks[0].execution_confidence + 0.1, 1.0)
            plan.adaptation_notes.append("Injected an early quick win to reduce startup friction.")

        if plan.planning_profile.burnout_risk > 0.6:
            plan.adaptation_notes.append("Burnout risk is elevated, so the plan is biased toward lighter wins first.")

        if plan.planning_profile.consistency_score < 0.4:
            plan.adaptation_notes.append("Consistency is fragile, so task density was kept intentionally light.")
        return plan
