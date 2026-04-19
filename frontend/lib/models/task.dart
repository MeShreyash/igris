const _taskUnset = Object();

class Task {
  const Task({
    required this.id,
    required this.title,
    required this.duration,
    required this.actualTimeSpent,
    required this.priority,
    required this.goalId,
    required this.status,
    required this.scheduledTime,
    required this.createdAt,
    required this.completedAt,
    required this.notificationEnabled,
    required this.alarmEnabled,
  });

  final String id;
  final String title;
  final int duration;
  final int actualTimeSpent;
  final int priority;
  final String goalId;
  final String status;
  final DateTime? scheduledTime;
  final DateTime createdAt;
  final DateTime? completedAt;
  final bool notificationEnabled;
  final bool alarmEnabled;

  bool get isCompleted => status == 'completed';
  bool get isSkipped => status == 'skipped';
  bool get isPending => status == 'pending';

  Task copyWith({
    String? id,
    String? title,
    int? duration,
    int? actualTimeSpent,
    int? priority,
    String? goalId,
    String? status,
    Object? scheduledTime = _taskUnset,
    DateTime? createdAt,
    DateTime? completedAt,
    bool? notificationEnabled,
    bool? alarmEnabled,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      duration: duration ?? this.duration,
      actualTimeSpent: actualTimeSpent ?? this.actualTimeSpent,
      priority: priority ?? this.priority,
      goalId: goalId ?? this.goalId,
      status: status ?? this.status,
      scheduledTime: identical(scheduledTime, _taskUnset)
          ? this.scheduledTime
          : scheduledTime as DateTime?,
      createdAt: createdAt ?? this.createdAt,
      completedAt: completedAt ?? this.completedAt,
      notificationEnabled: notificationEnabled ?? this.notificationEnabled,
      alarmEnabled: alarmEnabled ?? this.alarmEnabled,
    );
  }

  factory Task.fromJson(Map<String, dynamic> json) {
    return Task(
      id: json['id'] as String,
      title: json['title'] as String,
      duration: json['duration'] as int,
      actualTimeSpent: (json['actual_time_spent'] as num?)?.toInt() ?? 0,
      priority: json['priority'] as int,
      goalId: json['goal_id'] as String,
      status: json['status'] as String,
      scheduledTime: json['scheduled_time'] == null
          ? null
          : DateTime.parse(json['scheduled_time'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
      completedAt: json['completed_at'] == null
          ? null
          : DateTime.parse(json['completed_at'] as String),
      notificationEnabled: json['notification_enabled'] as bool? ?? true,
      alarmEnabled: json['alarm_enabled'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'duration': duration,
      'actual_time_spent': actualTimeSpent,
      'priority': priority,
      'goal_id': goalId,
      'status': status,
      'scheduled_time': scheduledTime?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'completed_at': completedAt?.toIso8601String(),
      'notification_enabled': notificationEnabled,
      'alarm_enabled': alarmEnabled,
    };
  }
}
