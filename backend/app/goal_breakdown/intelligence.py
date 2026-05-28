from __future__ import annotations

from math import ceil

from app.goal_breakdown.models import (
    ExecutionStyle,
    GoalBlueprint,
    GoalCategory,
    GoalComplexity,
    GoalInput,
)


class GoalIntelligenceEngine:
    CATEGORY_KEYWORDS: dict[GoalCategory, tuple[str, ...]] = {
        GoalCategory.LEARNING: ("learn", "study", "prepare", "interview", "course", "read"),
        GoalCategory.HEALTH: ("sleep", "health", "wellness", "stress"),
        GoalCategory.CAREER: ("career", "promotion", "job", "interview"),
        GoalCategory.FITNESS: ("fit", "gym", "run", "strength", "weight"),
        GoalCategory.FINANCE: ("finance", "save", "invest", "budget", "money"),
        GoalCategory.CREATIVE: ("write", "design", "art", "music", "create"),
        GoalCategory.STARTUP: ("startup", "launch", "app", "product", "market"),
        GoalCategory.HABIT: ("habit", "routine", "daily", "consistency"),
        GoalCategory.TRANSFORMATION: ("become", "improve", "discipline", "transform"),
    }

    def classify(self, goal: GoalInput) -> GoalBlueprint:
        text = f"{goal.title} {goal.description or ''}".lower()
        category = self._infer_category(text)
        complexity = self._infer_complexity(text, category, goal.metadata)
        horizon = self._estimate_horizon_weeks(text, category, complexity, goal.metadata)
        execution_style = self._execution_style(category)
        required_consistency = self._required_consistency(category, complexity)
        cognitive_intensity = self._cognitive_intensity(category)
        uncertainty = self._uncertainty_level(category, text)
        major_domains = self._major_domains(category)
        goal_importance = min(0.35 + (required_consistency * 0.25) + (cognitive_intensity * 0.2), 1.0)
        return GoalBlueprint(
            category=category,
            complexity=complexity,
            estimated_horizon_weeks=horizon,
            execution_style=execution_style,
            required_consistency=required_consistency,
            cognitive_intensity=cognitive_intensity,
            uncertainty_level=uncertainty,
            major_domains=major_domains,
            suggested_goal_importance=round(goal_importance, 4),
        )

    def _infer_category(self, text: str) -> GoalCategory:
        best = GoalCategory.GENERAL
        best_hits = 0
        for category, keywords in self.CATEGORY_KEYWORDS.items():
            hits = sum(1 for keyword in keywords if keyword in text)
            if hits > best_hits:
                best_hits = hits
                best = category
        return best

    def _infer_complexity(self, text: str, category: GoalCategory, metadata) -> GoalComplexity:
        token_count = len(text.split())
        ambiguity = any(token in text for token in ("improve", "become", "better", "discipline"))
        if ambiguity and token_count <= 4:
            return GoalComplexity.AMBIGUOUS
        if category in {GoalCategory.STARTUP, GoalCategory.TRANSFORMATION}:
            return GoalComplexity.HIGH
        if metadata.current_skill_level < 0.2 and category in {GoalCategory.LEARNING, GoalCategory.CAREER}:
            return GoalComplexity.HIGH
        if token_count > 10:
            return GoalComplexity.MODERATE
        return GoalComplexity.LOW

    def _estimate_horizon_weeks(self, text: str, category: GoalCategory, complexity: GoalComplexity, metadata) -> int:
        base = {
            GoalComplexity.LOW: 4,
            GoalComplexity.MODERATE: 8,
            GoalComplexity.HIGH: 16,
            GoalComplexity.AMBIGUOUS: 10,
        }[complexity]
        if category == GoalCategory.STARTUP:
            base += 6
        if metadata.target_date is not None:
            days = max((metadata.target_date - goal_date_today()).days, 7)
            return max(2, ceil(days / 7))
        return base

    @staticmethod
    def _execution_style(category: GoalCategory) -> ExecutionStyle:
        mapping = {
            GoalCategory.LEARNING: ExecutionStyle.STRUCTURED,
            GoalCategory.HEALTH: ExecutionStyle.IDENTITY_BASED,
            GoalCategory.CAREER: ExecutionStyle.STRUCTURED,
            GoalCategory.FITNESS: ExecutionStyle.REPETITIVE,
            GoalCategory.FINANCE: ExecutionStyle.STRUCTURED,
            GoalCategory.CREATIVE: ExecutionStyle.EXPLORATORY,
            GoalCategory.STARTUP: ExecutionStyle.PROJECT_BASED,
            GoalCategory.HABIT: ExecutionStyle.IDENTITY_BASED,
            GoalCategory.TRANSFORMATION: ExecutionStyle.IDENTITY_BASED,
            GoalCategory.GENERAL: ExecutionStyle.STRUCTURED,
        }
        return mapping[category]

    @staticmethod
    def _required_consistency(category: GoalCategory, complexity: GoalComplexity) -> float:
        base = 0.55 if category in {GoalCategory.LEARNING, GoalCategory.STARTUP} else 0.7
        if complexity == GoalComplexity.HIGH:
            base += 0.1
        return min(base, 1.0)

    @staticmethod
    def _cognitive_intensity(category: GoalCategory) -> float:
        return {
            GoalCategory.LEARNING: 0.85,
            GoalCategory.CAREER: 0.8,
            GoalCategory.STARTUP: 0.9,
            GoalCategory.CREATIVE: 0.7,
            GoalCategory.FINANCE: 0.65,
            GoalCategory.FITNESS: 0.45,
            GoalCategory.HEALTH: 0.35,
            GoalCategory.HABIT: 0.25,
            GoalCategory.TRANSFORMATION: 0.6,
            GoalCategory.GENERAL: 0.5,
        }[category]

    @staticmethod
    def _uncertainty_level(category: GoalCategory, text: str) -> float:
        base = 0.35 if category in {GoalCategory.LEARNING, GoalCategory.FITNESS} else 0.55
        if "launch" in text or "startup" in text:
            base += 0.2
        return min(base, 1.0)

    @staticmethod
    def _major_domains(category: GoalCategory) -> list[str]:
        mapping = {
            GoalCategory.LEARNING: ["foundations", "practice", "feedback", "revision"],
            GoalCategory.HEALTH: ["stability", "rituals", "monitoring"],
            GoalCategory.CAREER: ["preparation", "delivery", "feedback"],
            GoalCategory.FITNESS: ["routine", "progressive_load", "recovery"],
            GoalCategory.FINANCE: ["tracking", "decision_rules", "review"],
            GoalCategory.CREATIVE: ["skill", "output", "review"],
            GoalCategory.STARTUP: ["problem", "validation", "build", "distribution"],
            GoalCategory.HABIT: ["cue", "ritual", "tracking"],
            GoalCategory.TRANSFORMATION: ["identity", "routine", "measurement"],
            GoalCategory.GENERAL: ["clarity", "execution", "review"],
        }
        return mapping[category]


def goal_date_today():
    from datetime import date

    return date.today()
