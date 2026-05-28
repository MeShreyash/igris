from __future__ import annotations

from app.domain.task import EnergyLevel, TaskPriority
from app.goal_breakdown.models import ActionTask, FocusRequirement, GoalBlueprint, GoalCategory, GoalInput, Milestone, Objective, PlanningMetadata
from app.goal_breakdown.progression_engine import ProgressiveDifficultyEngine


class TaskGenerationEngine:
    def __init__(self, progression_engine: ProgressiveDifficultyEngine) -> None:
        self.progression_engine = progression_engine

    def generate(
        self,
        goal: GoalInput,
        blueprint: GoalBlueprint,
        objectives: list[Objective],
        milestones: list[Milestone],
    ) -> list[ActionTask]:
        objective_by_id = {objective.id: objective for objective in objectives}
        tasks: list[ActionTask] = []
        for stage, milestone in enumerate(milestones, start=1):
            objective = objective_by_id[milestone.objective_id]
            tasks.extend(self._tasks_for_milestone(goal, blueprint, objective, milestone, stage))
        return tasks

    def _tasks_for_milestone(
        self,
        goal: GoalInput,
        blueprint: GoalBlueprint,
        objective: Objective,
        milestone: Milestone,
        stage: int,
    ) -> list[ActionTask]:
        duration = self.progression_engine.task_duration(stage, goal.metadata)
        confidence = self.progression_engine.confidence_for_stage(stage, goal.metadata)
        quick_win_bias = self.progression_engine.quick_win_bias(stage, goal.metadata)
        templates = self._task_templates(goal.title, blueprint.category, objective.title)

        tasks: list[ActionTask] = []
        for index, title in enumerate(templates, start=1):
            quick_win = index == 1 and quick_win_bias >= 0.5
            tasks.append(
                ActionTask(
                    milestone_id=milestone.id,
                    objective_id=objective.id,
                    title=title,
                    description=f"Actionable step for {objective.title.lower()}",
                    estimated_duration=max(20, duration - (10 if quick_win else 0)),
                    priority=TaskPriority.VERY_HIGH if stage == 1 and quick_win else TaskPriority.HIGH,
                    energy_requirement=self._energy_requirement(blueprint.category, index),
                    focus_requirement=self._focus_requirement(blueprint.category, index),
                    execution_confidence=confidence + (0.08 if quick_win else 0.0),
                    urgency_level=min(0.25 + (stage * 0.12), 0.95),
                    goal_importance=blueprint.suggested_goal_importance,
                    context_key=objective.title.lower().replace(" ", "_"),
                    tags=[blueprint.category.value.lower(), objective.title.lower().replace(" ", "_")],
                    dependencies=[dependency.depends_on for dependency in objective.dependencies],
                    quick_win=quick_win,
                    progressive_stage=stage,
                )
            )
        return tasks

    @staticmethod
    def _task_templates(goal_title: str, category: GoalCategory, objective_title: str) -> list[str]:
        if category == GoalCategory.LEARNING:
            return [
                f"Study one focused concept for {goal_title}",
                f"Solve a targeted practice set for {objective_title.lower()}",
                f"Review mistakes and create a short revision note",
            ]
        if category == GoalCategory.STARTUP:
            return [
                f"Define the next smallest decision for {goal_title}",
                f"Validate one assumption with real evidence",
                f"Ship one small improvement tied to user value",
            ]
        if category == GoalCategory.FITNESS:
            return [
                f"Complete one manageable session for {goal_title}",
                f"Log progression and recovery notes",
                f"Prepare the next training session",
            ]
        return [
            f"Define the next concrete step for {goal_title}",
            f"Execute one focused session for {objective_title.lower()}",
            f"Reflect and tighten the next action",
        ]

    @staticmethod
    def _energy_requirement(category: GoalCategory, index: int) -> EnergyLevel:
        if category in {GoalCategory.LEARNING, GoalCategory.STARTUP} and index == 2:
            return EnergyLevel.HIGH
        if category == GoalCategory.FITNESS:
            return EnergyLevel.MEDIUM
        return EnergyLevel.MEDIUM if index > 1 else EnergyLevel.LOW

    @staticmethod
    def _focus_requirement(category: GoalCategory, index: int) -> FocusRequirement:
        if category in {GoalCategory.LEARNING, GoalCategory.STARTUP} and index != 1:
            return FocusRequirement.DEEP if index == 2 else FocusRequirement.MODERATE
        if category == GoalCategory.HABIT:
            return FocusRequirement.LIGHT
        return FocusRequirement.MODERATE
