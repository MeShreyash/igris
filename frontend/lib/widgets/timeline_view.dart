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
    required this.resolvedTasks,
    required this.currentTaskId,
    required this.activeTaskId,
    required this.nextTaskId,
    required this.didTaskScheduleChange,
    required this.goalNameFor,
    required this.isTaskPending,
    required this.timerSnapshot,
    required this.onTapTask,
    required this.onCompleteTask,
    required this.onSkipTask,
    required this.onToggleAlarm,
    required this.onPlayPomodoro,
    required this.onPausePomodoro,
    required this.onResetPomodoro,
    required this.onSkipPomodoro,
    required this.onOpenFocus,
    required this.onInsertTask,
  });

  final List<Task> tasks;
  final List<Task> resolvedTasks;
  final String? currentTaskId;
  final String? activeTaskId;
  final String? nextTaskId;
  final bool Function(String taskId) didTaskScheduleChange;
  final String Function(String? goalId) goalNameFor;
  final bool Function(String taskId) isTaskPending;
  final TimerSnapshot timerSnapshot;
  final ValueChanged<Task> onTapTask;
  final ValueChanged<Task> onCompleteTask;
  final ValueChanged<Task> onSkipTask;
  final ValueChanged<Task> onToggleAlarm;
  final ValueChanged<Task> onPlayPomodoro;
  final VoidCallback onPausePomodoro;
  final VoidCallback onResetPomodoro;
  final VoidCallback onSkipPomodoro;
  final ValueChanged<Task> onOpenFocus;
  final Future<void> Function(TaskDragPayload payload, int insertIndex)
      onInsertTask;

  @override
  Widget build(BuildContext context) {
    final overlapTaskIds = _findOverlappingTaskIds(tasks);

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
        if (overlapTaskIds.isNotEmpty) ...[
          const SizedBox(height: 12),
          const _TimelineNotice(
            label:
                'Some task times overlap. Refresh or rebuild if the order looks off.',
            tone: _NoticeTone.warning,
          ),
        ],
        const SizedBox(height: 18),
        if (tasks.isEmpty)
          const _TimelineEmptyState()
        else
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
                  isActive: tasks[index].id == activeTaskId,
                  isNext: tasks[index].id == nextTaskId,
                  isLater: tasks[index].id != currentTaskId &&
                      tasks[index].id != nextTaskId,
                  hasScheduleUpdate: didTaskScheduleChange(tasks[index].id),
                  isBusy: isTaskPending(tasks[index].id),
                  goalName: goalNameFor(tasks[index].goalId),
                  timerSnapshot: timerSnapshot,
                  onTap: () => onTapTask(tasks[index]),
                  onComplete: () => onCompleteTask(tasks[index]),
                  onSkip: () => onSkipTask(tasks[index]),
                  onToggleAlarm: () => onToggleAlarm(tasks[index]),
                  onPlayPomodoro: () => onPlayPomodoro(tasks[index]),
                  onPausePomodoro: onPausePomodoro,
                  onResetPomodoro: onResetPomodoro,
                  onSkipPomodoro: onSkipPomodoro,
                  onOpenFocus: () => onOpenFocus(tasks[index]),
                ),
              ),
          ],
        if (resolvedTasks.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            'Resolved',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 10),
          for (final task in resolvedTasks)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SwipeableTaskCard(
                task: task,
                isCurrent: false,
                isNext: false,
                isLater: false,
                hasScheduleUpdate: false,
                goalName: goalNameFor(task.goalId),
                isBusy: isTaskPending(task.id),
                timerSnapshot: timerSnapshot,
                onTap: () => onTapTask(task),
                onComplete: () {},
                onSkip: () {},
                onToggleAlarm: () => onToggleAlarm(task),
                onPlayPomodoro: () {},
                onPausePomodoro: () {},
                onResetPomodoro: () {},
                onSkipPomodoro: () {},
                onOpenFocus: () {},
              ),
            ),
        ],
      ],
    );
  }

  Set<String> _findOverlappingTaskIds(List<Task> tasks) {
    final overlapping = <String>{};
    DateTime? previousEnd;
    for (final task in tasks) {
      final start = task.scheduledTime;
      final end = task.scheduledEndTime;
      if (start == null || end == null) {
        continue;
      }
      if (previousEnd != null && start.isBefore(previousEnd)) {
        overlapping.add(task.id);
      }
      if (previousEnd == null || end.isAfter(previousEnd)) {
        previousEnd = end;
      }
    }
    return overlapping;
  }
}

class _TimelineDraggableRow extends StatelessWidget {
  const _TimelineDraggableRow({
    required this.task,
    required this.index,
    required this.isCurrent,
    required this.isActive,
    required this.isNext,
    required this.isLater,
    required this.hasScheduleUpdate,
    required this.isBusy,
    required this.goalName,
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
  final int index;
  final bool isCurrent;
  final bool isActive;
  final bool isNext;
  final bool isLater;
  final bool hasScheduleUpdate;
  final bool isBusy;
  final String goalName;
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
                  color: isActive
                      ? AppTheme.softBlue
                      : isCurrent
                          ? AppTheme.electricViolet
                          : AppTheme.line,
                  boxShadow: isCurrent || isActive
                      ? [
                          BoxShadow(
                            color: (isActive
                                    ? AppTheme.softBlue
                                    : AppTheme.neonPurple)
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
            isCurrent: isCurrent || isActive,
            isNext: isNext,
            isLater: isLater && !isActive,
            hasScheduleUpdate: hasScheduleUpdate,
            goalName: goalName,
            isBusy: isBusy,
            timerSnapshot: timerSnapshot,
            onTap: onTap,
            onComplete: onComplete,
            onSkip: onSkip,
            onToggleAlarm: onToggleAlarm,
            onPlayPomodoro: onPlayPomodoro,
            onPausePomodoro: onPausePomodoro,
            onResetPomodoro: onResetPomodoro,
            onSkipPomodoro: onSkipPomodoro,
            onOpenFocus: onOpenFocus,
          ),
        ),
      ],
    );

    return LongPressDraggable<TaskDragPayload>(
      maxSimultaneousDrags: isBusy ? 0 : 1,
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
              isCurrent: isCurrent || isActive,
              isNext: isNext,
              isLater: isLater && !isActive,
              hasScheduleUpdate: hasScheduleUpdate,
              goalName: goalName,
              isBusy: isBusy,
              timerSnapshot: timerSnapshot,
              onTap: () {},
              onComplete: () {},
              onSkip: () {},
              onToggleAlarm: () {},
              onPlayPomodoro: () {},
              onPausePomodoro: () {},
              onResetPomodoro: () {},
              onSkipPomodoro: () {},
              onOpenFocus: () {},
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

class _TimelineEmptyState extends StatelessWidget {
  const _TimelineEmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.panelAlt,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.line),
      ),
      child: const Text(
        'No tasks scheduled for today. Move tasks from Queue to build your plan.',
        style: TextStyle(color: AppTheme.textMuted, height: 1.5),
      ),
    );
  }
}

enum _NoticeTone { warning }

class _TimelineNotice extends StatelessWidget {
  const _TimelineNotice({required this.label, required this.tone});

  final String label;
  final _NoticeTone tone;

  @override
  Widget build(BuildContext context) {
    final color = switch (tone) {
      _NoticeTone.warning => const Color(0xFFE0A84B),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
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
