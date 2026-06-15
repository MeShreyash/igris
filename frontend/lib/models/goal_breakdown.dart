class GoalBreakdown {
  const GoalBreakdown({
    required this.category,
    required this.horizonWeeks,
    required this.objectives,
    required this.milestones,
    required this.suggestedTasks,
    required this.adaptationNotes,
  });

  final String category;
  final int horizonWeeks;
  final List<GoalBreakdownObjective> objectives;
  final List<GoalBreakdownMilestone> milestones;
  final List<GoalBreakdownTask> suggestedTasks;
  final List<String> adaptationNotes;

  factory GoalBreakdown.fromJson(Map<String, dynamic> json) {
    final plan = json['plan'] as Map<String, dynamic>? ?? const {};
    final blueprint = plan['blueprint'] as Map<String, dynamic>? ?? const {};
    return GoalBreakdown(
      category: blueprint['category'] as String? ?? 'GENERAL',
      horizonWeeks:
          (blueprint['estimated_horizon_weeks'] as num?)?.toInt() ?? 0,
      objectives: _mapList(
        plan['objectives'],
        GoalBreakdownObjective.fromJson,
      ),
      milestones: _mapList(
        plan['milestones'],
        GoalBreakdownMilestone.fromJson,
      ),
      suggestedTasks: _mapList(
        plan['tasks'],
        GoalBreakdownTask.fromJson,
      ),
      adaptationNotes: (plan['adaptation_notes'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(),
    );
  }
}

class GoalBreakdownObjective {
  const GoalBreakdownObjective({
    required this.title,
    required this.outcome,
  });

  final String title;
  final String outcome;

  factory GoalBreakdownObjective.fromJson(Map<String, dynamic> json) {
    return GoalBreakdownObjective(
      title: json['title'] as String? ?? 'Objective',
      outcome: json['measurable_outcome'] as String? ?? '',
    );
  }
}

class GoalBreakdownMilestone {
  const GoalBreakdownMilestone({
    required this.title,
    required this.targetWeek,
  });

  final String title;
  final int targetWeek;

  factory GoalBreakdownMilestone.fromJson(Map<String, dynamic> json) {
    return GoalBreakdownMilestone(
      title: json['title'] as String? ?? 'Milestone',
      targetWeek: (json['target_week'] as num?)?.toInt() ?? 1,
    );
  }
}

class GoalBreakdownTask {
  const GoalBreakdownTask({
    required this.title,
    required this.description,
    required this.duration,
    required this.priority,
    required this.quickWin,
  });

  final String title;
  final String description;
  final int duration;
  final int priority;
  final bool quickWin;

  factory GoalBreakdownTask.fromJson(Map<String, dynamic> json) {
    return GoalBreakdownTask(
      title: json['title'] as String? ?? 'Suggested task',
      description: json['description'] as String? ?? '',
      duration: (json['estimated_duration'] as num?)?.toInt() ?? 30,
      priority: (json['priority'] as num?)?.toInt() ?? 3,
      quickWin: json['quick_win'] as bool? ?? false,
    );
  }
}

List<T> _mapList<T>(
  Object? value,
  T Function(Map<String, dynamic>) mapper,
) {
  return (value as List<dynamic>? ?? const [])
      .whereType<Map<String, dynamic>>()
      .map(mapper)
      .toList();
}
