import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/task.dart';
import '../models/task_drag_payload.dart';
import '../models/timer_snapshot.dart';
import '../theme/app_theme.dart';
import 'swipeable_task_card.dart';

class TimelineView extends StatelessWidget {
  const TimelineView({
    super.key,
    required this.tasks,
    required this.currentTaskId,
    required this.timerSnapshot,
    required this.onTapTask,
    required this.onCompleteTask,
    required this.onSkipTask,
    required this.onToggleAlarm,
    required this.onPlayPomodoro,
    required this.onPausePomodoro,
    required this.onResetPomodoro,
    required this.onSkipPomodoro,
    required this.onInsertTask,
  });

  final List<Task> tasks;
  final String? currentTaskId;
  final TimerSnapshot timerSnapshot;
  final ValueChanged<Task> onTapTask;
  final ValueChanged<Task> onCompleteTask;
  final ValueChanged<Task> onSkipTask;
  final ValueChanged<Task> onToggleAlarm;
  final ValueChanged<Task> onPlayPomodoro;
  final VoidCallback onPausePomodoro;
  final VoidCallback onResetPomodoro;
  final VoidCallback onSkipPomodoro;
  final Future<void> Function(TaskDragPayload payload, int insertIndex)
      onInsertTask;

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
          'Swipe to complete or skip. Long press to reorder.',
          style: TextStyle(color: AppTheme.textMuted),
        ),
        const SizedBox(height: 18),
        for (var index = 0; index <= tasks.length; index++) ...[
          _InsertTarget(
            onAccept: (payload) => onInsertTask(payload, index),
          ),
          if (index < tasks.length)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _TimelineDraggableRow(
                task: tasks[index],
                index: index,
                isCurrent: tasks[index].id == currentTaskId,
                timerSnapshot: timerSnapshot,
                onTap: () => onTapTask(tasks[index]),
                onComplete: () => onCompleteTask(tasks[index]),
                onSkip: () => onSkipTask(tasks[index]),
                onToggleAlarm: () => onToggleAlarm(tasks[index]),
                onPlayPomodoro: () => onPlayPomodoro(tasks[index]),
                onPausePomodoro: onPausePomodoro,
                onResetPomodoro: onResetPomodoro,
                onSkipPomodoro: onSkipPomodoro,
              ),
            ),
        ],
      ],
    );
  }
}

class _TimelineDraggableRow extends StatelessWidget {
  const _TimelineDraggableRow({
    required this.task,
    required this.index,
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
  final int index;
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

  @override
  Widget build(BuildContext context) {
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 76,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              task.scheduledTime == null
                  ? '--:--'
                  : DateFormat('HH:mm').format(task.scheduledTime!.toLocal()),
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
                  color: isCurrent ? AppTheme.electricViolet : AppTheme.line,
                  boxShadow: isCurrent
                      ? [
                          BoxShadow(
                            color: AppTheme.neonPurple.withValues(alpha: 0.55),
                            blurRadius: 16,
                            spreadRadius: 2,
                          ),
                        ]
                      : null,
                ),
              ),
              Container(
                width: 1.5,
                height: 132,
                color: AppTheme.line,
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: SwipeableTaskCard(
            task: task,
            isCurrent: isCurrent,
            timerSnapshot: timerSnapshot,
            onTap: onTap,
            onComplete: onComplete,
            onSkip: onSkip,
            onToggleAlarm: onToggleAlarm,
            onPlayPomodoro: onPlayPomodoro,
            onPausePomodoro: onPausePomodoro,
            onResetPomodoro: onResetPomodoro,
            onSkipPomodoro: onSkipPomodoro,
          ),
        ),
      ],
    );

    return LongPressDraggable<TaskDragPayload>(
      data: TaskDragPayload(
        task: task,
        source: TaskDragSource.today,
        sourceIndex: index,
      ),
      feedback: Material(
        color: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Opacity(
            opacity: 0.94,
            child: SwipeableTaskCard(
              task: task,
              isCurrent: isCurrent,
              timerSnapshot: timerSnapshot,
              onTap: () {},
              onComplete: () {},
              onSkip: () {},
              onToggleAlarm: () {},
              onPlayPomodoro: () {},
              onPausePomodoro: () {},
              onResetPomodoro: () {},
              onSkipPomodoro: () {},
            ),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.24, child: row),
      child: row,
    );
  }
}

class _InsertTarget extends StatefulWidget {
  const _InsertTarget({required this.onAccept});

  final Future<void> Function(TaskDragPayload payload) onAccept;

  @override
  State<_InsertTarget> createState() => _InsertTargetState();
}

class _InsertTargetState extends State<_InsertTarget> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return DragTarget<TaskDragPayload>(
      onWillAcceptWithDetails: (_) {
        setState(() => _hovering = true);
        return true;
      },
      onLeave: (_) => setState(() => _hovering = false),
      onAcceptWithDetails: (details) async {
        setState(() => _hovering = false);
        await widget.onAccept(details.data);
      },
      builder: (context, candidateData, rejectedData) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: _hovering ? 36 : 10,
          margin: const EdgeInsets.only(left: 90, right: 8),
          decoration: BoxDecoration(
            color: _hovering
                ? AppTheme.electricViolet.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: _hovering
                  ? AppTheme.electricViolet.withValues(alpha: 0.55)
                  : Colors.transparent,
            ),
          ),
        );
      },
    );
  }
}
