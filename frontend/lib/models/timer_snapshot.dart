class TimerSnapshot {
  const TimerSnapshot({
    required this.isRunning,
    required this.isPaused,
    required this.isPomodoro,
    required this.remainingSeconds,
    required this.totalSeconds,
    required this.phaseLabel,
    this.taskId,
    this.taskTitle,
    this.completedPomodoros = 0,
  });

  final bool isRunning;
  final bool isPaused;
  final bool isPomodoro;
  final int remainingSeconds;
  final int totalSeconds;
  final String phaseLabel;
  final String? taskId;
  final String? taskTitle;
  final int completedPomodoros;

  const TimerSnapshot.idle()
      : isRunning = false,
        isPaused = false,
        isPomodoro = false,
        remainingSeconds = 0,
        totalSeconds = 0,
        phaseLabel = 'Idle',
        taskId = null,
        taskTitle = null,
        completedPomodoros = 0;

  TimerSnapshot copyWith({
    bool? isRunning,
    bool? isPaused,
    bool? isPomodoro,
    int? remainingSeconds,
    int? totalSeconds,
    String? phaseLabel,
    String? taskId,
    String? taskTitle,
    int? completedPomodoros,
  }) {
    return TimerSnapshot(
      isRunning: isRunning ?? this.isRunning,
      isPaused: isPaused ?? this.isPaused,
      isPomodoro: isPomodoro ?? this.isPomodoro,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      totalSeconds: totalSeconds ?? this.totalSeconds,
      phaseLabel: phaseLabel ?? this.phaseLabel,
      taskId: taskId ?? this.taskId,
      taskTitle: taskTitle ?? this.taskTitle,
      completedPomodoros: completedPomodoros ?? this.completedPomodoros,
    );
  }

  String get remainingLabel {
    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}
