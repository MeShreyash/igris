import 'package:flutter/material.dart';

import '../../models/assistant_intent.dart';
import '../../models/igris_goal.dart';
import '../../models/igris_task.dart';

class VoiceIntentParser {
  const VoiceIntentParser();

  VoiceIntent parse(
    String text, {
    required List<IgrisTask> tasks,
    required List<IgrisGoal> goals,
  }) {
    final normalized = text.trim().toLowerCase();
    final scheduledDate = _extractDate(normalized);
    final scheduledTime = _extractTime(normalized);
    final durationMinutes = _extractDurationMinutes(normalized);
    final priority = _extractPriority(normalized);
    final matchingTask = _matchTask(normalized, tasks);
    final matchingGoal = _matchGoal(normalized, goals);

    if (_isTimerCommand(normalized)) {
      final timerCommand = _extractTimerCommand(normalized);
      if (timerCommand == TimerCommandType.start &&
          durationMinutes == null &&
          !_mentionsPomodoro(normalized) &&
          matchingTask == null) {
        return VoiceIntent(
          type: VoiceIntentType.timerControl,
          originalText: text,
          confidence: 0.72,
          clarificationQuestion: 'How long should I run the timer?',
          timerCommand: timerCommand,
        );
      }

      return VoiceIntent(
        type: VoiceIntentType.timerControl,
        originalText: text,
        confidence: 0.95,
        referenceTaskTitle: matchingTask?.title,
        durationMinutes: durationMinutes,
        timerCommand: timerCommand,
        enablePomodoro: _mentionsPomodoro(normalized),
      );
    }

    if (_isCreateCommand(normalized)) {
      final title = _extractCreateTitle(normalized, tasks: tasks);
      if (title == null || title.isEmpty) {
        return VoiceIntent(
          type: VoiceIntentType.createTask,
          originalText: text,
          confidence: 0.58,
          clarificationQuestion: 'What task should I create?',
          scheduledDate: scheduledDate,
          scheduledTime: scheduledTime,
          durationMinutes: durationMinutes,
          priority: priority,
        );
      }

      return VoiceIntent(
        type: VoiceIntentType.createTask,
        originalText: text,
        confidence: 0.92,
        taskTitle: _titleCase(title),
        goalId: matchingGoal?.id,
        goalName: matchingGoal?.name,
        scheduledDate: scheduledDate,
        scheduledTime: scheduledTime,
        durationMinutes: durationMinutes,
        priority: priority,
        enablePomodoro: _mentionsPomodoro(normalized),
      );
    }

    if (_isCompleteCommand(normalized)) {
      if (matchingTask == null) {
        return VoiceIntent(
          type: VoiceIntentType.completeTask,
          originalText: text,
          confidence: 0.65,
          clarificationQuestion: 'Which task should I mark as done?',
        );
      }

      return VoiceIntent(
        type: VoiceIntentType.completeTask,
        originalText: text,
        confidence: 0.93,
        referenceTaskTitle: matchingTask.title,
      );
    }

    if (_isProgressCommand(normalized)) {
      if (matchingTask == null) {
        return VoiceIntent(
          type: VoiceIntentType.updateProgress,
          originalText: text,
          confidence: 0.68,
          clarificationQuestion: 'Which task should I update progress for?',
          durationMinutes: durationMinutes,
          progressPercent: _extractProgress(normalized),
        );
      }

      return VoiceIntent(
        type: VoiceIntentType.updateProgress,
        originalText: text,
        confidence: 0.9,
        referenceTaskTitle: matchingTask.title,
        durationMinutes: durationMinutes,
        progressPercent: _extractProgress(normalized),
      );
    }

    if (_isRescheduleCommand(normalized)) {
      return VoiceIntent(
        type: VoiceIntentType.reschedule,
        originalText: text,
        confidence: 0.9,
        referenceTaskTitle: matchingTask?.title,
        scheduledDate: scheduledDate,
        scheduledTime: scheduledTime,
        moveAllTasks: normalized.contains('all tasks'),
      );
    }

    if (_isEditCommand(normalized)) {
      if (matchingTask == null) {
        return VoiceIntent(
          type: VoiceIntentType.editTask,
          originalText: text,
          confidence: 0.64,
          clarificationQuestion: 'Which task should I change?',
          scheduledDate: scheduledDate,
          scheduledTime: scheduledTime,
          durationMinutes: durationMinutes,
          priority: priority,
          goalId: matchingGoal?.id,
        );
      }

      return VoiceIntent(
        type: VoiceIntentType.editTask,
        originalText: text,
        confidence: 0.9,
        referenceTaskTitle: matchingTask.title,
        scheduledDate: scheduledDate,
        scheduledTime: scheduledTime,
        durationMinutes: durationMinutes,
        priority: priority,
        goalId: matchingGoal?.id,
        goalName: matchingGoal?.name,
        enablePomodoro: _mentionsPomodoro(normalized),
      );
    }

    if (_isReminderCommand(normalized)) {
      return VoiceIntent(
        type: VoiceIntentType.reminder,
        originalText: text,
        confidence: 0.87,
        taskTitle: _extractReminderTitle(normalized),
        scheduledDate: scheduledDate,
        scheduledTime: scheduledTime,
      );
    }

    return VoiceIntent(
      type: VoiceIntentType.unknown,
      originalText: text,
      confidence: 0.32,
      clarificationQuestion:
          'Did you mean create a task, update a task, or control a timer?',
    );
  }

  bool _isCreateCommand(String text) =>
      text.contains('add a task') ||
      text.contains('add task') ||
      text.contains('create a task') ||
      text.contains('create task') ||
      text.contains('new task');

  bool _isEditCommand(String text) =>
      text.contains('change ') ||
      text.contains('update ') ||
      text.contains('edit ') ||
      text.contains('move ');

  bool _isCompleteCommand(String text) =>
      text.contains('mark ') ||
      text.contains('finished') ||
      text.contains('completed') ||
      text.contains('done');

  bool _isRescheduleCommand(String text) =>
      text.contains('replan') ||
      text.contains('reschedule') ||
      text.contains('move all tasks') ||
      text.contains('shift ');

  bool _isProgressCommand(String text) =>
      text.contains('studied for') ||
      text.contains('worked for') ||
      text.contains('completed half') ||
      text.contains('progress');

  bool _isTimerCommand(String text) =>
      text.contains('timer') ||
      text.contains('pomodoro') ||
      text.contains('focus session');

  bool _isReminderCommand(String text) =>
      text.contains('remind me') ||
      text.contains('set reminder') ||
      text.contains('set an alarm');

  TimerCommandType _extractTimerCommand(String text) {
    if (text.contains('pause')) {
      return TimerCommandType.pause;
    }
    if (text.contains('stop')) {
      return TimerCommandType.stop;
    }
    if (text.contains('pomodoro')) {
      return TimerCommandType.pomodoro;
    }
    return TimerCommandType.start;
  }

  bool _mentionsPomodoro(String text) => text.contains('pomodoro');

  int? _extractDurationMinutes(String text) {
    final hoursMatch = RegExp(r'(\d+)\s*(hour|hours)').firstMatch(text);
    if (hoursMatch != null) {
      return int.parse(hoursMatch.group(1)!) * 60;
    }

    final minuteMatch =
        RegExp(r'(\d+)\s*(minute|minutes|min)').firstMatch(text);
    if (minuteMatch != null) {
      return int.parse(minuteMatch.group(1)!);
    }

    return null;
  }

  int? _extractPriority(String text) {
    if (text.contains('priority 5') || text.contains('very high')) {
      return 5;
    }
    if (text.contains('priority 4') || text.contains('high')) {
      return 4;
    }
    if (text.contains('priority 3') || text.contains('medium')) {
      return 3;
    }
    if (text.contains('priority 2')) {
      return 2;
    }
    if (text.contains('priority 1') || text.contains('low')) {
      return 1;
    }

    final explicit = RegExp(r'priority(?: of)? .*? (\d)').firstMatch(text);
    return explicit != null ? int.tryParse(explicit.group(1)!) : null;
  }

  double? _extractProgress(String text) {
    if (text.contains('half')) {
      return 0.5;
    }
    final percentMatch = RegExp(r'(\d+)\s*%').firstMatch(text);
    if (percentMatch != null) {
      return (int.parse(percentMatch.group(1)!) / 100).clamp(0.0, 1.0);
    }
    return null;
  }

  DateTime? _extractDate(String text) {
    final now = DateTime.now();
    if (text.contains('tomorrow')) {
      return DateTime(now.year, now.month, now.day + 1);
    }
    if (text.contains('today')) {
      return DateTime(now.year, now.month, now.day);
    }
    return null;
  }

  TimeOfDay? _extractTime(String text) {
    final match =
        RegExp(r'(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b').firstMatch(text);
    if (match != null) {
      var hour = int.parse(match.group(1)!);
      final minute = int.tryParse(match.group(2) ?? '0') ?? 0;
      final period = match.group(3)!;
      if (period == 'pm' && hour != 12) {
        hour += 12;
      }
      if (period == 'am' && hour == 12) {
        hour = 0;
      }
      return TimeOfDay(hour: hour, minute: minute);
    }

    if (text.contains('morning')) {
      return const TimeOfDay(hour: 9, minute: 0);
    }
    if (text.contains('evening')) {
      return const TimeOfDay(hour: 18, minute: 0);
    }
    if (text.contains('night')) {
      return const TimeOfDay(hour: 20, minute: 0);
    }
    return null;
  }

  IgrisTask? _matchTask(String text, List<IgrisTask> tasks) {
    for (final task in tasks) {
      final normalizedTitle = task.title.toLowerCase();
      if (text.contains(normalizedTitle)) {
        return task;
      }

      final parts = normalizedTitle.split(' ');
      if (parts.isNotEmpty && text.contains(parts.first)) {
        return task;
      }
    }
    return null;
  }

  IgrisGoal? _matchGoal(String text, List<IgrisGoal> goals) {
    for (final goal in goals) {
      if (text.contains(goal.name.toLowerCase())) {
        return goal;
      }
    }
    return null;
  }

  String? _extractCreateTitle(
    String text, {
    required List<IgrisTask> tasks,
  }) {
    final match = RegExp(
      r'(?:add|create)(?: a)? task(?: to| for)? (.+?)(?: at \d{1,2}(?::\d{2})?\s*(?:am|pm)| tomorrow| today| for \d+| priority|$)',
    ).firstMatch(text);
    if (match != null) {
      return match.group(1)?.trim();
    }

    for (final task in tasks) {
      if (text.contains(task.title.toLowerCase())) {
        return task.title;
      }
    }
    return null;
  }

  String? _extractReminderTitle(String text) {
    final match =
        RegExp(r'(?:remind me|set reminder|set an alarm)(?: to)? (.+)')
            .firstMatch(text);
    return match?.group(1)?.trim();
  }

  String _titleCase(String input) {
    return input
        .split(' ')
        .where((part) => part.trim().isNotEmpty)
        .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
  }
}
