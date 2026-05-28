from __future__ import annotations

from datetime import datetime, time

from app.domain.task import EnergyLevel, TaskPriority, TaskStatus
from app.scheduler.models import AdaptiveTask, SchedulingMetadata

from app.goal_breakdown.models import ActionTask, GoalPlan


class SchedulerIntegrationMapper:
    def to_scheduler_tasks(self, plan: GoalPlan) -> list[AdaptiveTask]:
        deadline = (
            datetime.combine(plan.goal.metadata.target_date, time(23, 59))
            if plan.goal.metadata.target_date is not None
            else None
        )
        return [
            AdaptiveTask(
                id=task.id,
                title=task.title,
                description=task.description,
                estimated_duration=task.estimated_duration,
                priority=task.priority,
                deadline=deadline,
                status=TaskStatus.PENDING,
                energy_level_required=task.energy_requirement,
                focus_requirement=task.focus_requirement,
                preferred_time_window=None,
                goal_linkage=str(plan.goal.id),
                completion_history=plan.goal.metadata.completion_history,
                tags=task.tags,
                dependencies=task.dependencies,
                created_at=plan.goal.created_at,
                updated_at=plan.goal.created_at,
                can_split=task.focus_requirement.name != "LIGHT",
                minimum_split_minutes=25,
                buffer_minutes=10,
                scheduling_metadata=SchedulingMetadata(
                    goal_importance=task.goal_importance,
                    completion_confidence=task.execution_confidence,
                    consistency_boost=0.15 if task.quick_win else 0.0,
                    fatigue_cost=0.15 if task.focus_requirement.name == "DEEP" else 0.05,
                    context_key=task.context_key,
                    skip_count=0,
                    procrastination_score=max(0.0, 1.0 - plan.planning_profile.consistency_score),
                    historical_accuracy=1.0,
                    source="goal_breakdown_engine",
                ),
            )
            for task in plan.tasks
        ]
