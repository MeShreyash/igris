class TimelineBlock {
  const TimelineBlock({
    required this.id,
    required this.taskId,
    required this.startTime,
    required this.endTime,
    required this.kind,
  });

  final String id;
  final String? taskId;
  final DateTime startTime;
  final DateTime endTime;
  final String kind;

  factory TimelineBlock.fromJson(Map<String, dynamic> json) {
    return TimelineBlock(
      id: json['id'] as String,
      taskId: json['task_id'] as String?,
      startTime: DateTime.parse(json['start_time'] as String),
      endTime: DateTime.parse(json['end_time'] as String),
      kind: json['kind'] as String,
    );
  }
}
