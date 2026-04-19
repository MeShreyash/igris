import 'package:flutter/material.dart';

import '../../models/assistant_intent.dart';
import '../../models/assistant_result.dart';
import '../../models/igris_goal.dart';
import '../../models/igris_task.dart';
import '../notifications/notification_service.dart';
import '../timer/timer_service.dart';

class VoiceTaskHandlers {
  VoiceTaskHandlers({
    required AssistantNotificationService notificationService,
    required IgrisTimerService timerService,
  })  : _notificationService = notificationService,
        _timerService = timerService;

  final AssistantNotificationService _notificationService;
  final IgrisTimerService _timerService;

  AssistantResult createTaskFromVoice({
    required VoiceIntent intent,
    required List<IgrisTask> tasks,
    required List<IgrisGoal> goals,
    required void Function(IgrisTask task) onTaskCreated,
  }) {
    if (intent.taskTitle == null) {
      return AssistantResult(
        success: false,
        message: 'I need the task title before I can create it.',
        followUpQuestion: intent.clarificationQuestion,
        intent: intent,
      );
    }

    final goal =
        _resolveGoal(intent.goalId, intent.goalName, goals) ?? goals.last;
    final now = DateTime.now();
    final scheduledDate = intent.scheduledDate ?? now;
    final startLabel = _formatTime(intent.scheduledTime);
    final duration = intent.durationMinutes ?? 45;
    final newTask = IgrisTask(
      id: 'task-${now.microsecondsSinceEpoch}',
      title: intent.taskTitle!,
      goalId: goal.id,
      priority: intent.priority ?? 3,
      startLabel: startLabel ?? '--:--',
      endLabel: startLabel == null
          ? '--:--'
          : _formatEndLabel(intent.scheduledTime!, duration),
      minutes: duration,
      status:
          startLabel == null ? IgrisTaskStatus.pending : IgrisTaskStatus.active,
      actualTimeSpent: 0,
      scheduledForToday: _isToday(scheduledDate),
      createdAt: now,
      isPomodoroEnabled: intent.enablePomodoro ?? false,
      timerDuration: intent.enablePomodoro == true ? 25 : duration,
      deadline: scheduledDate.add(const Duration(days: 1)),
      details: 'Created by voice for ${goal.name}.',
    );

    onTaskCreated(newTask);
    final notifications = _notificationService.scheduleForTask(
      newTask,
      baseDate: scheduledDate,
    );

    return AssistantResult(
      success: true,
      message: startLabel == null
          ? 'Task created in your Drawer.'
          : 'Task created and scheduled for ${newTask.startLabel}.',
      intent: intent,
      notifications: notifications,
    );
  }

  AssistantResult editTaskFromVoice({
    required VoiceIntent intent,
    required List<IgrisTask> tasks,
    required void Function(IgrisTask updatedTask) onTaskUpdated,
  }) {
    final task = _findTask(intent.referenceTaskTitle, tasks);
    if (task == null) {
      return AssistantResult(
        success: false,
        message: 'I could not find that task.',
        followUpQuestion: intent.clarificationQuestion,
        intent: intent,
      );
    }

    final nextMinutes = intent.durationMinutes ?? task.minutes;
    final nextStartLabel = intent.scheduledTime == null
        ? task.startLabel
        : _formatTime(intent.scheduledTime!) ?? task.startLabel;

    final updated = task.copyWith(
      priority: intent.priority ?? task.priority,
      minutes: nextMinutes,
      startLabel: nextStartLabel,
      endLabel: nextStartLabel == '--:--'
          ? '--:--'
          : _formatEndLabel(
              intent.scheduledTime ?? _parseTime(task.startLabel),
              nextMinutes,
            ),
      isPomodoroEnabled: intent.enablePomodoro ?? task.isPomodoroEnabled,
      timerDuration:
          (intent.enablePomodoro ?? task.isPomodoroEnabled) ? 25 : nextMinutes,
    );

    onTaskUpdated(updated);
    return AssistantResult(
      success: true,
      message: 'Updated ${task.title}.',
      intent: intent,
      notifications: _notificationService.scheduleForTask(updated),
    );
  }

  AssistantResult completeTaskFromVoice({
    required VoiceIntent intent,
    required List<IgrisTask> tasks,
    required void Function(IgrisTask completedTask) onTaskUpdated,
  }) {
    final task = _findTask(intent.referenceTaskTitle, tasks);
    if (task == null) {
      return AssistantResult(
        success: false,
        message: 'I could not match that task to mark it complete.',
        followUpQuestion: intent.clarificationQuestion,
        intent: intent,
      );
    }

    final updated = task.copyWith(
      status: IgrisTaskStatus.completed,
      actualTimeSpent: task.minutes,
      scheduledForToday: true,
    );
    onTaskUpdated(updated);
    return AssistantResult(
      success: true,
      message: '${task.title} marked complete.',
      intent: intent,
    );
  }

  AssistantResult rescheduleFromVoice({
    required VoiceIntent intent,
    required List<IgrisTask> tasks,
    required void Function(List<IgrisTask> tasks) onTasksUpdated,
  }) {
    final targetDate =
        intent.scheduledDate ?? DateTime.now().add(const Duration(days: 1));
    final targetTime = intent.scheduledTime;

    final nextTasks = tasks.map((task) {
      final shouldMove = intent.moveAllTasks
          ? task.scheduledForToday && task.status != IgrisTaskStatus.completed
          : task.title == intent.referenceTaskTitle;
      if (!shouldMove) {
        return task;
      }

      final nextStart =
          targetTime == null ? task.startLabel : _formatTime(targetTime)!;
      return task.copyWith(
        scheduledForToday: _isToday(targetDate),
        startLabel: nextStart,
        endLabel: nextStart == '--:--'
            ? '--:--'
            : _formatEndLabel(
                targetTime ?? _parseTime(task.startLabel), task.minutes),
        status: IgrisTaskStatus.pending,
        actualTimeSpent: 0,
      );
    }).toList();

    onTasksUpdated(nextTasks);
    return AssistantResult(
      success: true,
      message: intent.moveAllTasks
          ? 'Moved your unfinished tasks into the next plan window.'
          : 'Task rescheduled.',
      intent: intent,
    );
  }

  AssistantResult updateProgressFromVoice({
    required VoiceIntent intent,
    required List<IgrisTask> tasks,
    required void Function(IgrisTask updatedTask) onTaskUpdated,
  }) {
    final task = _findTask(intent.referenceTaskTitle, tasks);
    if (task == null) {
      return AssistantResult(
        success: false,
        message: 'I need the task name before I can update progress.',
        followUpQuestion: intent.clarificationQuestion,
        intent: intent,
      );
    }

    final nextActualTime = intent.durationMinutes ??
        (intent.progressPercent != null
            ? (task.minutes * intent.progressPercent!).round()
            : task.actualTimeSpent);
    final nextStatus = nextActualTime >= task.minutes
        ? IgrisTaskStatus.completed
        : IgrisTaskStatus.active;

    final updated = task.copyWith(
      actualTimeSpent: nextActualTime,
      status: nextStatus,
    );
    onTaskUpdated(updated);
    return AssistantResult(
      success: true,
      message: 'Progress logged for ${task.title}.',
      intent: intent,
    );
  }

  AssistantResult controlTimerFromVoice({
    required VoiceIntent intent,
    required List<IgrisTask> tasks,
  }) {
    switch (intent.timerCommand) {
      case TimerCommandType.pause:
        final paused = _timerService.pause();
        return AssistantResult(
          success: true,
          message: 'Timer paused.',
          intent: intent,
          timerSnapshot: paused,
        );
      case TimerCommandType.stop:
        final stopped = _timerService.stop();
        return AssistantResult(
          success: true,
          message: 'Timer stopped.',
          intent: intent,
          timerSnapshot: stopped,
        );
      case TimerCommandType.pomodoro:
        final task = _findTask(intent.referenceTaskTitle, tasks);
        final started = _timerService.start(
          durationMinutes: 25,
          taskId: task?.id,
          taskTitle: task?.title,
          isPomodoro: true,
        );
        return AssistantResult(
          success: true,
          message: task == null
              ? 'Pomodoro started.'
              : 'Pomodoro started for ${task.title}.',
          intent: intent,
          timerSnapshot: started,
        );
      case TimerCommandType.start:
      case null:
        final task = _findTask(intent.referenceTaskTitle, tasks);
        final duration = intent.durationMinutes ?? task?.timerDuration ?? 30;
        final started = _timerService.start(
          durationMinutes: duration,
          taskId: task?.id,
          taskTitle: task?.title,
          isPomodoro: intent.enablePomodoro ?? task?.isPomodoroEnabled ?? false,
        );
        return AssistantResult(
          success: true,
          message: task == null
              ? 'Timer started for $duration minutes.'
              : 'Timer started for ${task.title}.',
          intent: intent,
          timerSnapshot: started,
        );
    }
  }

  AssistantResult createReminderFromVoice({
    required VoiceIntent intent,
  }) {
    final scheduledDate = intent.scheduledDate ?? DateTime.now();
    final scheduledTime =
        intent.scheduledTime ?? const TimeOfDay(hour: 18, minute: 0);
    final scheduledFor = DateTime(
      scheduledDate.year,
      scheduledDate.month,
      scheduledDate.day,
      scheduledTime.hour,
      scheduledTime.minute,
    );
    final notification = _notificationService.buildReminder(
      title: intent.taskTitle ?? 'General reminder',
      scheduledFor: scheduledFor,
      isAlarm: intent.originalText.toLowerCase().contains('alarm'),
    );
    return AssistantResult(
      success: true,
      message: 'Reminder scheduled.',
      intent: intent,
      notifications: [notification],
    );
  }

  IgrisTask? _findTask(String? title, List<IgrisTask> tasks) {
    if (title == null) {
      return null;
    }
    final normalized = title.toLowerCase();
    for (final task in tasks) {
      if (task.title.toLowerCase() == normalized) {
        return task;
      }
    }
    for (final task in tasks) {
      if (task.title.toLowerCase().contains(normalized) ||
          normalized.contains(task.title.toLowerCase())) {
        return task;
      }
    }
    return null;
  }

  IgrisGoal? _resolveGoal(
      String? goalId, String? goalName, List<IgrisGoal> goals) {
    for (final goal in goals) {
      if (goal.id == goalId) {
        return goal;
      }
      if (goalName != null &&
          goal.name.toLowerCase() == goalName.toLowerCase()) {
        return goal;
      }
    }
    return null;
  }

  String? _formatTime(TimeOfDay? time) {
    if (time == null) {
      return null;
    }
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  String _formatEndLabel(TimeOfDay? start, int minutes) {
    if (start == null) {
      return '--:--';
    }
    final started = DateTime(2024, 1, 1, start.hour, start.minute);
    final ended = started.add(Duration(minutes: minutes));
    return '${ended.hour.toString().padLeft(2, '0')}:${ended.minute.toString().padLeft(2, '0')}';
  }

  TimeOfDay? _parseTime(String label) {
    if (label == '--:--') {
      return null;
    }
    final parts = label.split(':');
    if (parts.length != 2) {
      return null;
    }
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) {
      return null;
    }
    return TimeOfDay(hour: hour, minute: minute);
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return now.year == date.year &&
        now.month == date.month &&
        now.day == date.day;
  }
}
