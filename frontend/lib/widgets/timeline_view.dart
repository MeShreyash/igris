import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';
import 'swipeable_task_card.dart';

class TimelineView extends StatelessWidget {
  const TimelineView({
    super.key,
    required this.tasks,
    required this.currentTaskId,
    required this.onTapTask,
    required this.onLongPressTask,
    required this.onCompleteTask,
    required this.onSkipTask,
    required this.onToggleNotification,
    required this.onToggleAlarm,
  });

  final List<Task> tasks;
  final String? currentTaskId;
  final ValueChanged<Task> onTapTask;
  final ValueChanged<Task> onLongPressTask;
  final ValueChanged<Task> onCompleteTask;
  final ValueChanged<Task> onSkipTask;
  final ValueChanged<Task> onToggleNotification;
  final ValueChanged<Task> onToggleAlarm;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Timeline',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Swipe to update execution. Use icons for reminders and alarms.',
          style: TextStyle(color: AppTheme.textMuted),
        ),
        const SizedBox(height: 18),
        ...tasks.map(
          (task) => Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 76,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      task.scheduledTime == null
                          ? '--:--'
                          : DateFormat('HH:mm')
                              .format(task.scheduledTime!.toLocal()),
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 24,
                  child: Column(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: task.id == currentTaskId
                              ? AppTheme.electricViolet
                              : AppTheme.line,
                          boxShadow: task.id == currentTaskId
                              ? [
                                  BoxShadow(
                                    color: AppTheme.neonPurple
                                        .withValues(alpha: 0.55),
                                    blurRadius: 16,
                                    spreadRadius: 2,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                      Container(
                        width: 1.5,
                        height: 112,
                        color: AppTheme.line,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: SwipeableTaskCard(
                    task: task,
                    isCurrent: task.id == currentTaskId,
                    onTap: () => onTapTask(task),
                    onLongPress: () => onLongPressTask(task),
                    onComplete: () => onCompleteTask(task),
                    onSkip: () => onSkipTask(task),
                    onToggleNotification: () => onToggleNotification(task),
                    onToggleAlarm: () => onToggleAlarm(task),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
