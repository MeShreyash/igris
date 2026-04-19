import 'package:flutter/material.dart';

enum VoiceIntentType {
  createTask,
  editTask,
  completeTask,
  reschedule,
  updateProgress,
  timerControl,
  reminder,
  unknown,
}

enum TimerCommandType { start, pause, stop, pomodoro }

class VoiceIntent {
  const VoiceIntent({
    required this.type,
    required this.originalText,
    required this.confidence,
    this.taskTitle,
    this.referenceTaskTitle,
    this.goalId,
    this.goalName,
    this.scheduledDate,
    this.scheduledTime,
    this.durationMinutes,
    this.priority,
    this.progressPercent,
    this.moveAllTasks = false,
    this.timerCommand,
    this.enablePomodoro,
    this.clarificationQuestion,
  });

  final VoiceIntentType type;
  final String originalText;
  final double confidence;
  final String? taskTitle;
  final String? referenceTaskTitle;
  final String? goalId;
  final String? goalName;
  final DateTime? scheduledDate;
  final TimeOfDay? scheduledTime;
  final int? durationMinutes;
  final int? priority;
  final double? progressPercent;
  final bool moveAllTasks;
  final TimerCommandType? timerCommand;
  final bool? enablePomodoro;
  final String? clarificationQuestion;

  bool get needsClarification => clarificationQuestion != null;

  String get label {
    switch (type) {
      case VoiceIntentType.createTask:
        return 'Create task';
      case VoiceIntentType.editTask:
        return 'Edit task';
      case VoiceIntentType.completeTask:
        return 'Complete task';
      case VoiceIntentType.reschedule:
        return 'Reschedule';
      case VoiceIntentType.updateProgress:
        return 'Update progress';
      case VoiceIntentType.timerControl:
        return 'Timer control';
      case VoiceIntentType.reminder:
        return 'Reminder';
      case VoiceIntentType.unknown:
        return 'Unknown';
    }
  }
}
