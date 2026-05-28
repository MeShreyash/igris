from __future__ import annotations

from app.goal_breakdown.models import ActionTask, DailyActionUnit, GoalInput, UserPlanningProfile


class WorkloadModelingEngine:
    def build_profile(self, goal: GoalInput) -> UserPlanningProfile:
        weekly_hours = max(goal.metadata.weekly_availability_hours, 2.0)
        consistency = (
            sum(1 for value in goal.metadata.completion_history[-10:] if value) / max(len(goal.metadata.completion_history[-10:]), 1)
            if goal.metadata.completion_history
            else 0.6
        )
        momentum = max(0.3, consistency - (goal.metadata.burnout_risk * 0.25))
        return UserPlanningProfile(
            user_id=goal.user_id,
            sustainable_weekly_hours=weekly_hours * max(0.65, 1.0 - goal.metadata.burnout_risk * 0.5),
            max_daily_focus_minutes=120 if goal.metadata.burnout_risk > 0.6 else 180,
            preferred_session_minutes=35 if goal.metadata.preferred_intensity < 0.5 else 50,
            burnout_risk=goal.metadata.burnout_risk,
            consistency_score=consistency,
            momentum_score=momentum,
            avoidance_pattern_score=min(1.0, 1.0 - consistency),
        )

    def build_daily_units(self, tasks: list[ActionTask], profile: UserPlanningProfile) -> list[DailyActionUnit]:
        units: list[DailyActionUnit] = []
        current_tasks: list[ActionTask] = []
        current_minutes = 0
        target_minutes = min(profile.preferred_session_minutes * 2, profile.max_daily_focus_minutes)

        for task in tasks:
            if current_tasks and current_minutes + task.estimated_duration > target_minutes:
                units.append(self._make_unit(current_tasks, current_minutes))
                current_tasks = []
                current_minutes = 0
            current_tasks.append(task)
            current_minutes += task.estimated_duration
        if current_tasks:
            units.append(self._make_unit(current_tasks, current_minutes))
        return units

    @staticmethod
    def _make_unit(tasks: list[ActionTask], minutes: int) -> DailyActionUnit:
        quick_win_count = sum(1 for task in tasks if task.quick_win)
        difficulty_band = max(task.progressive_stage for task in tasks)
        psychological_load = max(0.1, (minutes / 120) + (difficulty_band * 0.08) - (quick_win_count * 0.12))
        return DailyActionUnit(
            title=tasks[0].title if len(tasks) == 1 else f"{tasks[0].title} + {len(tasks) - 1} more",
            task_ids=[task.id for task in tasks],
            estimated_total_minutes=minutes,
            difficulty_band=difficulty_band,
            psychological_load=round(psychological_load, 4),
        )
