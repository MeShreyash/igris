class IgrisGoal {
  const IgrisGoal({
    required this.id,
    required this.name,
    required this.priority,
    required this.progress,
  });

  final String id;
  final String name;
  final int priority;
  final double progress;

  factory IgrisGoal.fromJson(Map<String, dynamic> json) {
    return IgrisGoal(
      id: json['id'] as String,
      name: json['name'] as String,
      priority: json['priority'] as int,
      progress: (json['progress'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
