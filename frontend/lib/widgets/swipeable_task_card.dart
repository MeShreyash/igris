import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';

class SwipeableTaskCard extends StatelessWidget {
  const SwipeableTaskCard({
    super.key,
    required this.task,
    required this.isCurrent,
    required this.onTap,
    required this.onLongPress,
    required this.onComplete,
    required this.onSkip,
    required this.onToggleNotification,
    required this.onToggleAlarm,
  });

  final Task task;
  final bool isCurrent;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onComplete;
  final VoidCallback onSkip;
  final VoidCallback onToggleNotification;
  final VoidCallback onToggleAlarm;

  @override
  Widget build(BuildContext context) {
    final isCompleted = task.isCompleted;
    final isSkipped = task.isSkipped;
    final timeLabel = task.scheduledTime == null
        ? 'Unscheduled'
        : DateFormat('hh:mm a').format(task.scheduledTime!.toLocal());

    return Dismissible(
      key: ValueKey(task.id),
      background: const _SwipeBackground(
        alignment: Alignment.centerLeft,
        color: AppTheme.neonPurple,
        icon: Icons.check_rounded,
        label: 'Completed',
      ),
      secondaryBackground: const _SwipeBackground(
        alignment: Alignment.centerRight,
        color: Color(0xFF7A2334),
        icon: Icons.keyboard_double_arrow_right_rounded,
        label: 'Skipped',
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          onComplete();
        } else {
          onSkip();
        }
        return false;
      },
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.panel,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isSkipped
                  ? const Color(0xFF7A2334).withValues(alpha: 0.42)
                  : isCurrent
                      ? AppTheme.neonPurple.withValues(alpha: 0.9)
                      : AppTheme.line,
              width: isCurrent ? 1.4 : 1,
            ),
            boxShadow: [
              if (isCurrent)
                BoxShadow(
                  color: AppTheme.neonPurple.withValues(alpha: 0.18),
                  blurRadius: 24,
                ),
              if (isSkipped)
                BoxShadow(
                  color: const Color(0xFF7A2334).withValues(alpha: 0.16),
                  blurRadius: 20,
                ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                task.title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: isCompleted || isSkipped
                          ? AppTheme.textMuted
                          : AppTheme.textPrimary,
                      fontWeight: FontWeight.w700,
                      decoration:
                          isCompleted ? TextDecoration.lineThrough : null,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                '$timeLabel  •  ${task.duration} min  •  P${task.priority}',
                style: const TextStyle(color: AppTheme.textMuted),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _StatusBadge(status: task.status),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Toggle notification',
                    onPressed: onToggleNotification,
                    icon: Icon(
                      task.notificationEnabled
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_off_rounded,
                      color: task.notificationEnabled
                          ? AppTheme.softBlue
                          : AppTheme.textMuted,
                      size: 20,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Toggle alarm',
                    onPressed: onToggleAlarm,
                    icon: Icon(
                      task.alarmEnabled
                          ? Icons.alarm_on_rounded
                          : Icons.alarm_off_rounded,
                      color: task.alarmEnabled
                          ? const Color(0xFFE57373)
                          : AppTheme.textMuted,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _statusColor(status).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: _statusColor(status),
          fontWeight: FontWeight.w700,
          fontSize: 11,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  static Color _statusColor(String status) {
    switch (status) {
      case 'completed':
        return AppTheme.softBlue;
      case 'pending':
        return AppTheme.electricViolet;
      case 'skipped':
        return const Color(0xFFE57373);
      default:
        return AppTheme.textMuted;
    }
  }
}

class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground({
    required this.alignment,
    required this.color,
    required this.icon,
    required this.label,
  });

  final Alignment alignment;
  final Color color;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      alignment: alignment,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (alignment == Alignment.centerRight)
            Text(
              label,
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          if (alignment == Alignment.centerRight) const SizedBox(width: 8),
          Icon(icon, color: color),
          if (alignment == Alignment.centerLeft) const SizedBox(width: 8),
          if (alignment == Alignment.centerLeft)
            Text(
              label,
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }
}
