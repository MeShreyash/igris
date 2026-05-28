from __future__ import annotations

from app.goal_breakdown.models import DependencyLink, ExecutionPhase, GoalBlueprint, GoalCategory, GoalInput, Objective


class ObjectiveGenerationEngine:
    def generate(self, goal: GoalInput, blueprint: GoalBlueprint, phases: list[ExecutionPhase]) -> list[Objective]:
        category_templates = {
            GoalCategory.LEARNING: [
                ("Build foundations", "Complete the core basics without gaps"),
                ("Deliberate practice", "Practice targeted problem sets and feedback loops"),
                ("Performance consolidation", "Translate knowledge into timed execution"),
                ("Revision system", "Create recurring review loops"),
            ],
            GoalCategory.STARTUP: [
                ("Validate the problem", "Confirm a real user pain point worth solving"),
                ("Shape the solution", "Define a small believable solution scope"),
                ("Build the minimum product", "Create a usable thin version"),
                ("Reach first users", "Get real usage and signal"),
            ],
            GoalCategory.FITNESS: [
                ("Establish training rhythm", "Make sessions regular and sustainable"),
                ("Build base capacity", "Improve baseline strength or endurance"),
                ("Track progression", "Create measurable progression loops"),
            ],
        }
        raw = category_templates.get(
            blueprint.category,
            [
                ("Clarify the path", "Remove ambiguity and define the execution map"),
                ("Build consistent execution", "Convert the goal into repeatable action"),
                ("Measure progress", "Review whether the plan is actually working"),
            ],
        )
        objectives: list[Objective] = []
        previous_id = None
        for index, (title, description) in enumerate(raw, start=1):
            objective = Objective(
                title=title if goal.title.lower() not in title.lower() else title,
                description=f"{description} for {goal.title}.",
                measurable_outcome=self._measurable_outcome(goal, blueprint.category, index),
                priority=min(index + 1, 5),
                phase_order=min(index, len(phases)),
                dependencies=(
                    [DependencyLink(depends_on=previous_id, reason="sequential buildup")] if previous_id else []
                ),
                confidence_weight=max(0.35, 0.8 - (index * 0.08)),
            )
            previous_id = objective.id
            objectives.append(objective)
        for phase, objective in zip(phases, objectives, strict=False):
            phase.objectives.append(objective.id)
        return objectives

    @staticmethod
    def _measurable_outcome(goal: GoalInput, category: GoalCategory, index: int) -> str:
        if category == GoalCategory.LEARNING:
            outcomes = [
                "complete the basic syllabus coverage",
                "finish at least 3 targeted practice loops",
                "improve timed accuracy in mock conditions",
                "build a weekly revision cadence",
            ]
            return outcomes[min(index - 1, len(outcomes) - 1)]
        if category == GoalCategory.STARTUP:
            outcomes = [
                "collect and synthesize problem evidence",
                "define a narrow MVP scope",
                "ship a first usable version",
                "get first user feedback",
            ]
            return outcomes[min(index - 1, len(outcomes) - 1)]
        return f"show visible progress in {goal.title.lower()}"
