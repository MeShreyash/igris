import '../../models/igris_task.dart';
import '../../models/notification_event.dart';

class AssistantNotificationService {
  List<NotificationEvent> scheduleForTask(
    IgrisTask task, {
    DateTime? baseDate,
  }) {
    final scheduledAt = _resolveTaskStart(task, baseDate: baseDate);
    if (scheduledAt == null) {
      return const [];
    }

    return [
      NotificationEvent(
        id: '${task.id}-reminder',
        title: 'Upcoming: ${task.title}',
        body: 'Execution begins in 10 minutes.',
        scheduledFor: scheduledAt.subtract(const Duration(minutes: 10)),
        isAlarm: false,
      ),
      NotificationEvent(
        id: '${task.id}-start',
        title: 'Start ${task.title}',
        body: 'The scheduled block is live now.',
        scheduledFor: scheduledAt,
        isAlarm: task.priority >= 5,
      ),
    ];
  }

  NotificationEvent buildReminder({
    required String title,
    required DateTime scheduledFor,
    bool isAlarm = false,
  }) {
    return NotificationEvent(
      id: 'reminder-${scheduledFor.millisecondsSinceEpoch}',
      title: isAlarm ? 'Alarm' : 'Reminder',
      body: title,
      scheduledFor: scheduledFor,
      isAlarm: isAlarm,
    );
  }

  DateTime? _resolveTaskStart(
    IgrisTask task, {
    DateTime? baseDate,
  }) {
    if (task.startLabel == '--:--') {
      return null;
    }

    final parts = task.startLabel.split(':');
    if (parts.length != 2) {
      return null;
    }

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) {
      return null;
    }

    final now = baseDate ?? DateTime.now();
    return DateTime(now.year, now.month, now.day, hour, minute);
  }
}
