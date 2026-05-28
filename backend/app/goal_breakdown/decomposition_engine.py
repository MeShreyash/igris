from __future__ import annotations

from app.goal_breakdown.models import ExecutionPhase, GoalBlueprint, GoalCategory, GoalInput


class GoalDecompositionEngine:
    def build_phases(self, goal: GoalInput, blueprint: GoalBlueprint) -> list[ExecutionPhase]:
        templates = {
            GoalCategory.LEARNING: ["Foundation", "Skill Building", "Performance", "Revision"],
            GoalCategory.STARTUP: ["Problem Discovery", "Validation", "Build", "Launch"],
            GoalCategory.FITNESS: ["Routine Setup", "Consistency", "Progressive Overload", "Review"],
            GoalCategory.HABIT: ["Friction Reduction", "Consistency", "Automation"],
            GoalCategory.HEALTH: ["Stabilize", "Reinforce", "Protect"],
        }
        labels = templates.get(blueprint.category, ["Clarify", "Execute", "Refine"])
        return [
            ExecutionPhase(
                title=label,
                phase_order=index + 1,
                focus=f"{label.lower()} for {goal.title}",
            )
            for index, label in enumerate(labels)
        ]
