const _taskUnset = Object();

class Task {
  const Task({
    required this.id,
    required this.title,
    required this.duration,
    required this.timeSpent,
    required this.priority,
    required this.goalId,
    required this.status,
    required this.deadline,
    required this.createdAt,
    required this.completedAt,
    required this.rescheduleCount,
    required this.alarmEnabled,
    this.todayOrder,
    this.queueOrder,
    this.scheduledTime,
    this.scheduledEndTime,
  });

  final String id;
  final String title;
  final int duration;
  final int timeSpent;
  final int priority;
  final String? goalId;
  final String status;
  final DateTime? deadline;
  final DateTime createdAt;
  final DateTime? completedAt;
  final int rescheduleCount;
  final bool alarmEnabled;
  final int? todayOrder;
  final int? queueOrder;
  final DateTime? scheduledTime;
  final DateTime? scheduledEndTime;

  bool get isCompleted => status == 'completed';
  bool get isInProgress => status == 'in_progress';
  bool get isPending => status == 'pending';
  bool get isSkipped => status == 'skipped';

  Task copyWith({
    String? id,
    String? title,
    int? duration,
    int? timeSpent,
    int? priority,
    String? goalId,
    String? status,
    Object? deadline = _taskUnset,
    Object? scheduledTime = _taskUnset,
    Object? scheduledEndTime = _taskUnset,
    DateTime? createdAt,
    DateTime? completedAt,
    int? rescheduleCount,
    bool? alarmEnabled,
    Object? todayOrder = _taskUnset,
    Object? queueOrder = _taskUnset,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      duration: duration ?? this.duration,
      timeSpent: timeSpent ?? this.timeSpent,
      priority: priority ?? this.priority,
      goalId: goalId ?? this.goalId,
      status: status ?? this.status,
      deadline: identical(deadline, _taskUnset)
          ? this.deadline
          : deadline as DateTime?,
      scheduledTime: identical(scheduledTime, _taskUnset)
          ? this.scheduledTime
          : scheduledTime as DateTime?,
      scheduledEndTime: identical(scheduledEndTime, _taskUnset)
          ? this.scheduledEndTime
          : scheduledEndTime as DateTime?,
      createdAt: createdAt ?? this.createdAt,
      completedAt: completedAt ?? this.completedAt,
      rescheduleCount: rescheduleCount ?? this.rescheduleCount,
      alarmEnabled: alarmEnabled ?? this.alarmEnabled,
      todayOrder: identical(todayOrder, _taskUnset)
          ? this.todayOrder
          : todayOrder as int?,
      queueOrder: identical(queueOrder, _taskUnset)
          ? this.queueOrder
          : queueOrder as int?,
    );
  }

  factory Task.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status'] as String? ?? 'PENDING').toLowerCase();
    return Task(
      id: json['id'] as String,
      title: json['title'] as String,
      duration: json['duration'] as int,
      timeSpent: (json['time_spent'] as num?)?.toInt() ?? 0,
      priority: json['priority'] as int,
      goalId: json['goal_id'] as String?,
      status: rawStatus,
      deadline: json['deadline'] == null
          ? null
          : DateTime.parse(json['deadline'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
      completedAt: json['completed_at'] == null
          ? null
          : DateTime.parse(json['completed_at'] as String),
      rescheduleCount: (json['reschedule_count'] as num?)?.toInt() ?? 0,
      alarmEnabled: json['alarm_enabled'] as bool? ?? false,
      todayOrder: (json['today_order'] as num?)?.toInt(),
      queueOrder: (json['queue_order'] as num?)?.toInt(),
      scheduledEndTime: json['scheduled_end_time'] == null
          ? null
          : DateTime.parse(json['scheduled_end_time'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'duration': duration,
      'time_spent': timeSpent,
      'priority': priority,
      'goal_id': goalId,
      'status': status,
      'deadline': deadline?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'completed_at': completedAt?.toIso8601String(),
      'reschedule_count': rescheduleCount,
      'alarm_enabled': alarmEnabled,
      'today_order': todayOrder,
      'queue_order': queueOrder,
      'scheduled_end_time': scheduledEndTime?.toIso8601String(),
    };
  }
}
