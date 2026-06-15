class IgrisMvpStats {
  const IgrisMvpStats({
    required this.summary,
    required this.execution,
    required this.quality,
    required this.strategy,
    required this.progress,
    required this.insights,
    required this.trend,
  });

  final MvpSummary summary;
  final MvpExecution execution;
  final MvpQuality quality;
  final MvpStrategy strategy;
  final MvpProgress progress;
  final List<String> insights;
  final List<MvpTrendPoint> trend;

  factory IgrisMvpStats.fromJson(Map<String, dynamic> json) {
    return IgrisMvpStats(
      summary: MvpSummary.fromJson(json['summary'] as Map<String, dynamic>),
      execution:
          MvpExecution.fromJson(json['execution'] as Map<String, dynamic>),
      quality: MvpQuality.fromJson(json['quality'] as Map<String, dynamic>),
      strategy: MvpStrategy.fromJson(json['strategy'] as Map<String, dynamic>),
      progress: MvpProgress.fromJson(json['progress'] as Map<String, dynamic>),
      insights: (json['insights'] as List<dynamic>)
          .map((item) => item as String)
          .toList(),
      trend: (json['trend'] as List<dynamic>? ?? const [])
          .map((item) => MvpTrendPoint.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

class MvpSummary {
  const MvpSummary({
    required this.productivityScore,
    required this.weeklyChange,
  });

  final int productivityScore;
  final String weeklyChange;

  factory MvpSummary.fromJson(Map<String, dynamic> json) {
    return MvpSummary(
      productivityScore: json['productivity_score'] as int,
      weeklyChange: json['weekly_change'] as String,
    );
  }
}

class MvpExecution {
  const MvpExecution({
    required this.tasksCompleted,
    required this.tasksPlanned,
    required this.completionRate,
    required this.planCompletionRate,
    required this.highPriorityCompletionRate,
    required this.skipRate,
    required this.skippedTasks,
    required this.plannedHighPriorityTasks,
    required this.completedHighPriorityTasks,
    required this.plannedMinutes,
    required this.completedMinutes,
    required this.overloadStatus,
    required this.overflowCount,
    required this.scheduleStability,
    required this.totalProductiveMinutes,
    required this.streak,
    required this.spilloverRate,
  });

  final int tasksCompleted;
  final int tasksPlanned;
  final double completionRate;
  final double planCompletionRate;
  final double highPriorityCompletionRate;
  final double skipRate;
  final int skippedTasks;
  final int plannedHighPriorityTasks;
  final int completedHighPriorityTasks;
  final int plannedMinutes;
  final int completedMinutes;
  final String overloadStatus;
  final int? overflowCount;
  final int? scheduleStability;
  final int totalProductiveMinutes;
  final int streak;
  final double spilloverRate;

  factory MvpExecution.fromJson(Map<String, dynamic> json) {
    return MvpExecution(
      tasksCompleted: json['tasks_completed'] as int,
      tasksPlanned: json['tasks_planned'] as int,
      completionRate: (json['completion_rate'] as num).toDouble(),
      planCompletionRate: (json['plan_completion_rate'] as num?)?.toDouble() ??
          (json['completion_rate'] as num).toDouble(),
      highPriorityCompletionRate:
          (json['high_priority_completion_rate'] as num?)?.toDouble() ?? 0,
      skipRate: (json['skip_rate'] as num?)?.toDouble() ?? 0,
      skippedTasks: json['skipped_tasks'] as int? ?? 0,
      plannedHighPriorityTasks:
          json['planned_high_priority_tasks'] as int? ?? 0,
      completedHighPriorityTasks:
          json['completed_high_priority_tasks'] as int? ?? 0,
      plannedMinutes: json['planned_minutes'] as int? ?? 0,
      completedMinutes: json['completed_minutes'] as int? ?? 0,
      overloadStatus: json['overload_status'] as String? ?? 'low',
      overflowCount: json['overflow_count'] as int?,
      scheduleStability: json['schedule_stability'] as int?,
      totalProductiveMinutes: json['total_productive_minutes'] as int,
      streak: json['streak'] as int,
      spilloverRate: (json['spillover_rate'] as num).toDouble(),
    );
  }
}

class MvpQuality {
  const MvpQuality({
    required this.focusTime,
    required this.focusMinutes,
    required this.efficiencyScore,
  });

  final int focusTime;
  final int focusMinutes;
  final double efficiencyScore;

  factory MvpQuality.fromJson(Map<String, dynamic> json) {
    return MvpQuality(
      focusTime: json['focus_time'] as int,
      focusMinutes: json['focus_minutes'] as int? ?? json['focus_time'] as int,
      efficiencyScore: (json['efficiency_score'] as num).toDouble(),
    );
  }
}

class MvpStrategy {
  const MvpStrategy({
    required this.highValueWorkRatio,
    required this.goalAlignmentRate,
    required this.goalAlignment,
  });

  final double highValueWorkRatio;
  final double goalAlignmentRate;
  final List<MvpGoalAlignment> goalAlignment;

  factory MvpStrategy.fromJson(Map<String, dynamic> json) {
    return MvpStrategy(
      highValueWorkRatio: (json['high_value_work_ratio'] as num).toDouble(),
      goalAlignmentRate: (json['goal_alignment_rate'] as num?)?.toDouble() ?? 0,
      goalAlignment: (json['goal_alignment'] as List<dynamic>)
          .map(
              (item) => MvpGoalAlignment.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

class MvpGoalAlignment {
  const MvpGoalAlignment({
    required this.goalName,
    required this.percent,
  });

  final String goalName;
  final double percent;

  factory MvpGoalAlignment.fromJson(Map<String, dynamic> json) {
    return MvpGoalAlignment(
      goalName: json['goal_name'] as String,
      percent: (json['percent'] as num).toDouble(),
    );
  }
}

class MvpProgress {
  const MvpProgress({
    required this.tasksCompletedDiff,
    required this.focusTimeDiff,
    required this.efficiencyDiff,
    required this.thisWeekCompleted,
    required this.lastWeekCompleted,
  });

  final int tasksCompletedDiff;
  final int focusTimeDiff;
  final double efficiencyDiff;
  final int thisWeekCompleted;
  final int lastWeekCompleted;

  factory MvpProgress.fromJson(Map<String, dynamic> json) {
    return MvpProgress(
      tasksCompletedDiff: json['tasks_completed_diff'] as int,
      focusTimeDiff: json['focus_time_diff'] as int,
      efficiencyDiff: (json['efficiency_diff'] as num).toDouble(),
      thisWeekCompleted: json['this_week_completed'] as int? ??
          (json['tasks_completed_diff'] as int? ?? 0),
      lastWeekCompleted: json['last_week_completed'] as int? ?? 0,
    );
  }
}

class MvpTrendPoint {
  const MvpTrendPoint({
    required this.label,
    required this.value,
  });

  final String label;
  final double value;

  factory MvpTrendPoint.fromJson(Map<String, dynamic> json) {
    return MvpTrendPoint(
      label: json['label'] as String,
      value: (json['value'] as num).toDouble(),
    );
  }
}
