enum IgrisTaskStatus { completed, active, pending, skipped }

class IgrisTask {
  const IgrisTask({
    required this.id,
    required this.title,
    required this.goalId,
    required this.priority,
    required this.startLabel,
    required this.endLabel,
    required this.minutes,
    required this.status,
    required this.actualTimeSpent,
    required this.scheduledForToday,
    required this.createdAt,
    required this.isPomodoroEnabled,
    required this.timerDuration,
    this.deadline,
    this.details,
  });

  final String id;
  final String title;
  final String goalId;
  final int priority;
  final String startLabel;
  final String endLabel;
  final int minutes;
  final IgrisTaskStatus status;
  final int actualTimeSpent;
  final bool scheduledForToday;
  final DateTime createdAt;
  final bool isPomodoroEnabled;
  final int timerDuration;
  final DateTime? deadline;
  final String? details;

  int get timeSpent => actualTimeSpent;

  IgrisTask copyWith({
    String? id,
    String? title,
    String? goalId,
    int? priority,
    String? startLabel,
    String? endLabel,
    int? minutes,
    IgrisTaskStatus? status,
    int? actualTimeSpent,
    bool? scheduledForToday,
    DateTime? createdAt,
    bool? isPomodoroEnabled,
    int? timerDuration,
    DateTime? deadline,
    String? details,
  }) {
    return IgrisTask(
      id: id ?? this.id,
      title: title ?? this.title,
      goalId: goalId ?? this.goalId,
      priority: priority ?? this.priority,
      startLabel: startLabel ?? this.startLabel,
      endLabel: endLabel ?? this.endLabel,
      minutes: minutes ?? this.minutes,
      status: status ?? this.status,
      actualTimeSpent: actualTimeSpent ?? this.actualTimeSpent,
      scheduledForToday: scheduledForToday ?? this.scheduledForToday,
      createdAt: createdAt ?? this.createdAt,
      isPomodoroEnabled: isPomodoroEnabled ?? this.isPomodoroEnabled,
      timerDuration: timerDuration ?? this.timerDuration,
      deadline: deadline ?? this.deadline,
      details: details ?? this.details,
    );
  }
}
