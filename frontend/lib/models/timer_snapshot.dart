class TimerSnapshot {
  const TimerSnapshot({
    required this.isRunning,
    required this.isPaused,
    required this.isPomodoro,
    required this.isBreak,
    required this.remainingSeconds,
    required this.totalSeconds,
    required this.phaseLabel,
    required this.startedAt,
    this.taskId,
    this.taskTitle,
    this.completedPomodoros = 0,
  });

  final bool isRunning;
  final bool isPaused;
  final bool isPomodoro;
  final bool isBreak;
  final int remainingSeconds;
  final int totalSeconds;
  final String phaseLabel;
  final DateTime? startedAt;
  final String? taskId;
  final String? taskTitle;
  final int completedPomodoros;

  const TimerSnapshot.idle()
      : isRunning = false,
        isPaused = false,
        isPomodoro = false,
        isBreak = false,
        remainingSeconds = 0,
        totalSeconds = 0,
        phaseLabel = 'Idle',
        startedAt = null,
        taskId = null,
        taskTitle = null,
        completedPomodoros = 0;

  TimerSnapshot copyWith({
    bool? isRunning,
    bool? isPaused,
    bool? isPomodoro,
    bool? isBreak,
    int? remainingSeconds,
    int? totalSeconds,
    String? phaseLabel,
    DateTime? startedAt,
    String? taskId,
    String? taskTitle,
    int? completedPomodoros,
  }) {
    return TimerSnapshot(
      isRunning: isRunning ?? this.isRunning,
      isPaused: isPaused ?? this.isPaused,
      isPomodoro: isPomodoro ?? this.isPomodoro,
      isBreak: isBreak ?? this.isBreak,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      totalSeconds: totalSeconds ?? this.totalSeconds,
      phaseLabel: phaseLabel ?? this.phaseLabel,
      startedAt: startedAt ?? this.startedAt,
      taskId: taskId ?? this.taskId,
      taskTitle: taskTitle ?? this.taskTitle,
      completedPomodoros: completedPomodoros ?? this.completedPomodoros,
    );
  }

  bool get hasActiveTask => taskId != null;

  double get progress {
    if (totalSeconds <= 0) {
      return 0;
    }
    final elapsed = totalSeconds - remainingSeconds;
    return (elapsed / totalSeconds).clamp(0.0, 1.0);
  }

  String get remainingLabel {
    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}
