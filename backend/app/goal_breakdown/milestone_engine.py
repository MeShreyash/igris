from __future__ import annotations

from math import ceil

from app.goal_breakdown.models import GoalBlueprint, GoalPlan, GoalComplexity, GoalInput, Milestone, Objective


class MilestoneGenerationEngine:
    def generate(self, goal: GoalInput, blueprint: GoalBlueprint, objectives: list[Objective]) -> list[Milestone]:
        total_weeks = max(blueprint.estimated_horizon_weeks, len(objectives))
        spacing = max(1, ceil(total_weeks / max(len(objectives), 1)))
        compression_safe = blueprint.complexity != GoalComplexity.HIGH

        milestones: list[Milestone] = []
        for index, objective in enumerate(objectives, start=1):
            target_week = min(index * spacing, total_weeks)
            milestones.append(
                Milestone(
                    objective_id=objective.id,
                    title=f"{objective.title} milestone",
                    description=f"Visible checkpoint for {objective.title.lower()}",
                    target_week=target_week,
                    psychological_value=max(0.45, 0.85 - (index * 0.08)),
                    compression_safe=compression_safe,
                    success_criteria=[
                        objective.measurable_outcome,
                        "progress is visible and easy to explain",
                    ],
                )
            )
        return milestones
