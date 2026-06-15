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
    required this.isNext,
    required this.isLater,
    required this.hasScheduleUpdate,
    required this.goalName,
    required this.isBusy,
    required this.timerSnapshot,
    required this.onTap,
    required this.onComplete,
    required this.onSkip,
    required this.onToggleAlarm,
    required this.onPlayPomodoro,
    required this.onPausePomodoro,
    required this.onResetPomodoro,
    required this.onSkipPomodoro,
    required this.onOpenFocus,
  });

  final Task task;
  final bool isCurrent;
  final bool isNext;
  final bool isLater;
  final bool hasScheduleUpdate;
  final String goalName;
  final bool isBusy;
  final TimerSnapshot timerSnapshot;
  final VoidCallback onTap;
  final VoidCallback onComplete;
  final VoidCallback onSkip;
  final VoidCallback onToggleAlarm;
  final VoidCallback onPlayPomodoro;
  final VoidCallback onPausePomodoro;
  final VoidCallback onResetPomodoro;
  final VoidCallback onSkipPomodoro;
  final VoidCallback onOpenFocus;

  bool get _isActivePomodoroTask => timerSnapshot.taskId == task.id;

  @override
  Widget build(BuildContext context) {
    final isCompleted = task.isCompleted;
    final isSkipped = task.isSkipped;
    final isResolved = isCompleted || isSkipped;
    final timeLabel = _buildTimeLabel();
    final cardBorder = _isActivePomodoroTask
        ? AppTheme.softBlue.withValues(alpha: 0.95)
        : isCurrent
            ? AppTheme.neonPurple.withValues(alpha: 0.9)
            : isNext
                ? AppTheme.electricViolet.withValues(alpha: 0.6)
                : AppTheme.line;

    return Dismissible(
      key: ValueKey(task.id),
      direction: isResolved || isBusy
          ? DismissDirection.none
          : DismissDirection.horizontal,
      movementDuration: const Duration(milliseconds: 180),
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
        if (direction == DismissDirection.startToEnd &&
            !isResolved &&
            !isBusy) {
          onComplete();
        }
        if (direction == DismissDirection.endToStart &&
            !isResolved &&
            !isBusy) {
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
            color: isResolved ? AppTheme.panelAlt : AppTheme.panel,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: cardBorder,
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
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (isCurrent)
                    const _TopPill(label: 'Now', color: AppTheme.neonPurple),
                  if (isNext && !isCurrent)
                    const _TopPill(
                        label: 'Next', color: AppTheme.electricViolet),
                  if (isLater)
                    const _TopPill(label: 'Later', color: AppTheme.textMuted),
                  if (isCompleted)
                    const _TopPill(
                        label: 'Completed', color: AppTheme.softBlue),
                  if (isSkipped)
                    const _TopPill(
                      label: 'Skipped',
                      color: Color(0xFFE57373),
                    ),
                  if (hasScheduleUpdate)
                    const _TopPill(
                      label: 'Updated',
                      color: AppTheme.softBlue,
                    ),
                  if (_isActivePomodoroTask)
                    const _TopPill(label: 'Focus', color: AppTheme.softBlue),
                  if (isBusy)
                    const _TopPill(label: 'Syncing', color: AppTheme.textMuted),
                ],
              ),
              if (isCurrent ||
                  isNext ||
                  isLater ||
                  isCompleted ||
                  isSkipped ||
                  _isActivePomodoroTask ||
                  isBusy)
                const SizedBox(height: 12),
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
                                    color: isResolved
                                        ? AppTheme.textMuted
                                        : AppTheme.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    decoration: isResolved
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$timeLabel  •  ${task.duration} min  •  ${_priorityLabel(task.priority)}',
                          style: TextStyle(
                            color: hasScheduleUpdate
                                ? AppTheme.softBlue
                                : AppTheme.textMuted,
                            fontWeight: hasScheduleUpdate
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _MetaChip(
                              label: goalName.isEmpty ? 'Unassigned' : goalName,
                              icon: Icons.flag_rounded,
                            ),
                            _MetaChip(
                              label: _statusLabel(task.status),
                              icon: _statusIcon(task.status),
                            ),
                          ],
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
                      onPressed: isBusy ? null : onToggleAlarm,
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
                  if (!isResolved)
                    IconButton(
                      onPressed: isBusy ? null : onOpenFocus,
                      icon: const Icon(Icons.center_focus_strong_rounded),
                      color: _isActivePomodoroTask
                          ? AppTheme.softBlue
                          : AppTheme.textMuted,
                      tooltip: 'Open Focus Mode',
                    ),
                  if (_isActivePomodoroTask)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            timerSnapshot.remainingLabel,
                            style: const TextStyle(
                              color: AppTheme.softBlue,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            timerSnapshot.phaseLabel,
                            style: const TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  _PomodoroControls(
                    isActiveTask: _isActivePomodoroTask,
                    isRunning: _isActivePomodoroTask && timerSnapshot.isRunning,
                    isPaused: _isActivePomodoroTask && timerSnapshot.isPaused,
                    enabled: !isResolved && !isBusy,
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

  String _buildTimeLabel() {
    final start = task.scheduledTime;
    if (start == null) {
      return 'Unscheduled';
    }
    final startLabel = DateFormat('hh:mm a').format(start.toLocal());
    final end = task.scheduledEndTime;
    if (end == null) {
      return startLabel;
    }
    final endLabel = DateFormat('hh:mm a').format(end.toLocal());
    return '$startLabel - $endLabel';
  }

  String _priorityLabel(int priority) {
    switch (priority) {
      case 1:
        return 'Very high';
      case 2:
        return 'High';
      case 3:
        return 'Medium';
      case 4:
        return 'Low';
      default:
        return 'P$priority';
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'completed':
        return 'Completed';
      case 'in_progress':
        return 'Active';
      case 'skipped':
        return 'Skipped';
      default:
        return 'Pending';
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'completed':
        return Icons.check_circle_rounded;
      case 'in_progress':
        return Icons.play_circle_rounded;
      case 'skipped':
        return Icons.skip_next_rounded;
      default:
        return Icons.schedule_rounded;
    }
  }
}

class _PomodoroControls extends StatelessWidget {
  const _PomodoroControls({
    required this.isActiveTask,
    required this.isRunning,
    required this.isPaused,
    required this.enabled,
    required this.onPlay,
    required this.onPause,
    required this.onReset,
    required this.onSkip,
  });

  final bool isActiveTask;
  final bool isRunning;
  final bool isPaused;
  final bool enabled;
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
          onPressed: !enabled || isRunning ? null : onPlay,
          icon: Icon(
            Icons.play_arrow_rounded,
            color: isRunning ? AppTheme.line : AppTheme.softBlue,
          ),
        ),
        IconButton(
          tooltip: 'Pause timer',
          onPressed: enabled && isRunning ? onPause : null,
          icon: Icon(
            Icons.pause_rounded,
            color: isRunning ? AppTheme.softBlue : AppTheme.line,
          ),
        ),
        IconButton(
          tooltip: 'Skip focus block',
          onPressed: enabled && isActiveTask ? onSkip : null,
          icon: Icon(
            Icons.skip_next_rounded,
            color: isActiveTask ? AppTheme.textMuted : AppTheme.line,
          ),
        ),
        IconButton(
          tooltip: 'Reset timer',
          onPressed: enabled && isActiveTask ? onReset : null,
          icon: Icon(
            Icons.replay_rounded,
            color: isActiveTask ? AppTheme.textMuted : AppTheme.line,
          ),
        ),
      ],
    );
  }
}

class _TopPill extends StatelessWidget {
  const _TopPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppTheme.panelAlt,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTheme.textMuted),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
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
