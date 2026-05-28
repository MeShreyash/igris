import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/task.dart';
import '../models/timer_snapshot.dart';
import '../theme/app_theme.dart';

class SwipeableTaskCard extends StatelessWidget {
  const SwipeableTaskCard({
    super.key,
    required this.task,
    required this.isCurrent,
    required this.timerSnapshot,
    required this.onTap,
    required this.onComplete,
    required this.onSkip,
    required this.onToggleAlarm,
    required this.onPlayPomodoro,
    required this.onPausePomodoro,
    required this.onResetPomodoro,
    required this.onSkipPomodoro,
  });

  final Task task;
  final bool isCurrent;
  final TimerSnapshot timerSnapshot;
  final VoidCallback onTap;
  final VoidCallback onComplete;
  final VoidCallback onSkip;
  final VoidCallback onToggleAlarm;
  final VoidCallback onPlayPomodoro;
  final VoidCallback onPausePomodoro;
  final VoidCallback onResetPomodoro;
  final VoidCallback onSkipPomodoro;

  bool get _isActivePomodoroTask => timerSnapshot.taskId == task.id;

  @override
  Widget build(BuildContext context) {
    final isCompleted = task.isCompleted;
    final timeLabel = task.scheduledTime == null
        ? 'Unscheduled'
        : DateFormat('hh:mm a').format(task.scheduledTime!.toLocal());

    return Dismissible(
      key: ValueKey(task.id),
      direction:
          isCompleted ? DismissDirection.none : DismissDirection.horizontal,
      background: const _SwipeBackground(
        alignment: Alignment.centerLeft,
        color: AppTheme.softBlue,
        icon: Icons.check_rounded,
        label: 'Completed',
      ),
      secondaryBackground: const _SwipeBackground(
        alignment: Alignment.centerRight,
        color: Color(0xFFE57373),
        icon: Icons.skip_next_rounded,
        label: 'Skipped',
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd && !isCompleted) {
          onComplete();
        }
        if (direction == DismissDirection.endToStart && !isCompleted) {
          onSkip();
        }
        return false;
      },
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.panel,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: _isActivePomodoroTask
                  ? AppTheme.softBlue.withValues(alpha: 0.95)
                  : isCurrent
                      ? AppTheme.neonPurple.withValues(alpha: 0.9)
                      : AppTheme.line,
              width: _isActivePomodoroTask || isCurrent ? 1.4 : 1,
            ),
            boxShadow: [
              if (_isActivePomodoroTask)
                BoxShadow(
                  color: AppTheme.softBlue.withValues(alpha: 0.18),
                  blurRadius: 24,
                )
              else if (isCurrent)
                BoxShadow(
                  color: AppTheme.neonPurple.withValues(alpha: 0.18),
                  blurRadius: 24,
                ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.title,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    color: isCompleted
                                        ? AppTheme.textMuted
                                        : AppTheme.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    decoration: isCompleted
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$timeLabel  •  ${task.duration} min  •  P${task.priority}',
                          style: const TextStyle(color: AppTheme.textMuted),
                        ),
                      ],
                    ),
                  ),
                  AnimatedScale(
                    duration: const Duration(milliseconds: 180),
                    scale: task.alarmEnabled ? 1.04 : 1,
                    child: IconButton(
                      tooltip:
                          task.alarmEnabled ? 'Disable alarm' : 'Enable alarm',
                      onPressed: onToggleAlarm,
                      icon: Icon(
                        task.alarmEnabled
                            ? Icons.alarm_on_rounded
                            : Icons.alarm_add_rounded,
                        color: task.alarmEnabled
                            ? AppTheme.electricViolet
                            : AppTheme.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _StatusBadge(status: task.status),
                  const Spacer(),
                  if (_isActivePomodoroTask)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Text(
                        timerSnapshot.remainingLabel,
                        style: const TextStyle(
                          color: AppTheme.softBlue,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  _PomodoroControls(
                    isActiveTask: _isActivePomodoroTask,
                    isRunning: _isActivePomodoroTask && timerSnapshot.isRunning,
                    isPaused: _isActivePomodoroTask && timerSnapshot.isPaused,
                    onPlay: onPlayPomodoro,
                    onPause: onPausePomodoro,
                    onReset: onResetPomodoro,
                    onSkip: onSkipPomodoro,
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

class _PomodoroControls extends StatelessWidget {
  const _PomodoroControls({
    required this.isActiveTask,
    required this.isRunning,
    required this.isPaused,
    required this.onPlay,
    required this.onPause,
    required this.onReset,
    required this.onSkip,
  });

  final bool isActiveTask;
  final bool isRunning;
  final bool isPaused;
  final VoidCallback onPlay;
  final VoidCallback onPause;
  final VoidCallback onReset;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 2,
      children: [
        IconButton(
          tooltip:
              isPaused || !isActiveTask ? 'Play focus timer' : 'Focus running',
          onPressed: isRunning ? null : onPlay,
          icon: Icon(
            Icons.play_arrow_rounded,
            color: isRunning ? AppTheme.line : AppTheme.softBlue,
          ),
        ),
        IconButton(
          tooltip: 'Pause timer',
          onPressed: isRunning ? onPause : null,
          icon: Icon(
            Icons.pause_rounded,
            color: isRunning ? AppTheme.softBlue : AppTheme.line,
          ),
        ),
        IconButton(
          tooltip: 'Skip focus block',
          onPressed: isActiveTask ? onSkip : null,
          icon: Icon(
            Icons.skip_next_rounded,
            color: isActiveTask ? AppTheme.textMuted : AppTheme.line,
          ),
        ),
        IconButton(
          tooltip: 'Reset timer',
          onPressed: isActiveTask ? onReset : null,
          icon: Icon(
            Icons.replay_rounded,
            color: isActiveTask ? AppTheme.textMuted : AppTheme.line,
          ),
        ),
      ],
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
      case 'in_progress':
        return AppTheme.electricViolet;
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
