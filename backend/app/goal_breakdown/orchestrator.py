from __future__ import annotations

from app.goal_breakdown.adaptation_engine import AdaptivePlanningEngine
from app.goal_breakdown.decomposition_engine import GoalDecompositionEngine
from app.goal_breakdown.intelligence import GoalIntelligenceEngine
from app.goal_breakdown.milestone_engine import MilestoneGenerationEngine
from app.goal_breakdown.models import GoalInput, GoalPlan
from app.goal_breakdown.momentum_engine import BehavioralMomentumEngine
from app.goal_breakdown.objective_engine import ObjectiveGenerationEngine
from app.goal_breakdown.progression_engine import ProgressiveDifficultyEngine
from app.goal_breakdown.task_generation_engine import TaskGenerationEngine
from app.goal_breakdown.workload_engine import WorkloadModelingEngine


class GoalBreakdownOrchestrator:
    def __init__(
        self,
        intelligence_engine: GoalIntelligenceEngine,
        decomposition_engine: GoalDecompositionEngine,
        objective_engine: ObjectiveGenerationEngine,
        milestone_engine: MilestoneGenerationEngine,
        progression_engine: ProgressiveDifficultyEngine,
        task_generation_engine: TaskGenerationEngine,
        workload_engine: WorkloadModelingEngine,
        momentum_engine: BehavioralMomentumEngine,
        adaptation_engine: AdaptivePlanningEngine,
    ) -> None:
        self.intelligence_engine = intelligence_engine
        self.decomposition_engine = decomposition_engine
        self.objective_engine = objective_engine
        self.milestone_engine = milestone_engine
        self.progression_engine = progression_engine
        self.task_generation_engine = task_generation_engine
        self.workload_engine = workload_engine
        self.momentum_engine = momentum_engine
        self.adaptation_engine = adaptation_engine

    def build_plan(self, goal: GoalInput) -> GoalPlan:
        blueprint = self.intelligence_engine.classify(goal)
        phases = self.decomposition_engine.build_phases(goal, blueprint)
        objectives = self.objective_engine.generate(goal, blueprint, phases)
        milestones = self.milestone_engine.generate(goal, blueprint, objectives)
        tasks = self.task_generation_engine.generate(goal, blueprint, objectives, milestones)
        planning_profile = self.workload_engine.build_profile(goal)
        daily_units = self.workload_engine.build_daily_units(tasks, planning_profile)

        plan = GoalPlan(
            goal=goal,
            blueprint=blueprint,
            phases=phases,
            objectives=objectives,
            milestones=milestones,
            tasks=tasks,
            daily_units=daily_units,
            planning_profile=planning_profile,
            metadata={
                "estimated_horizon_weeks": blueprint.estimated_horizon_weeks,
                "execution_style": blueprint.execution_style,
            },
        )
        plan = self.momentum_engine.shape(plan)
        plan = self.adaptation_engine.adapt(plan)
        plan.daily_units = self.workload_engine.build_daily_units(plan.tasks, plan.planning_profile)
        return plan
