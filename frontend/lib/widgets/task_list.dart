import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/task.dart';
import '../models/task_drag_payload.dart';
import '../theme/app_theme.dart';

class TaskList extends StatelessWidget {
  const TaskList({
    super.key,
    required this.tasks,
    required this.goalNameFor,
    required this.isTaskPending,
    required this.wasTaskMovedBackToQueue,
    required this.onCreateTask,
    required this.onTapTask,
    required this.onEditTask,
    required this.onDeleteTask,
    required this.onMoveToToday,
    required this.onInsertTask,
  });

  final List<Task> tasks;
  final String Function(String? goalId) goalNameFor;
  final bool Function(String taskId) isTaskPending;
  final bool Function(String taskId) wasTaskMovedBackToQueue;
  final VoidCallback onCreateTask;
  final ValueChanged<Task> onTapTask;
  final ValueChanged<Task> onEditTask;
  final ValueChanged<Task> onDeleteTask;
  final ValueChanged<Task> onMoveToToday;
  final Future<void> Function(TaskDragPayload payload, int insertIndex)
      onInsertTask;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.panel,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'No tasks in Queue. Add a task or move one back from Today.',
              style: TextStyle(color: AppTheme.textMuted, height: 1.5),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onCreateTask,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Task'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        for (var index = 0; index <= tasks.length; index++) ...[
          _QueueInsertTarget(
            onAccept: (payload) => onInsertTask(payload, index),
          ),
          if (index < tasks.length)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: LongPressDraggable<TaskDragPayload>(
                maxSimultaneousDrags: isTaskPending(tasks[index].id) ? 0 : 1,
                data: TaskDragPayload(
                  task: tasks[index],
                  source: TaskDragSource.queue,
                  sourceIndex: index,
                ),
                feedback: Material(
                  color: Colors.transparent,
                  child: SizedBox(
                    width: 320,
                    child: DrawerTaskCard(
                      task: tasks[index],
                      goalName: goalNameFor(tasks[index].goalId),
                      isBusy: isTaskPending(tasks[index].id),
                      wasMovedFromToday:
                          wasTaskMovedBackToQueue(tasks[index].id),
                      onTap: () {},
                      onEdit: () {},
                      onDelete: () {},
                      onMoveToToday: () {},
                      dragging: true,
                    ),
                  ),
                ),
                childWhenDragging: Opacity(
                  opacity: 0.25,
                  child: DrawerTaskCard(
                    task: tasks[index],
                    goalName: goalNameFor(tasks[index].goalId),
                    isBusy: isTaskPending(tasks[index].id),
                    wasMovedFromToday: wasTaskMovedBackToQueue(tasks[index].id),
                    onTap: () => onTapTask(tasks[index]),
                    onEdit: () => onEditTask(tasks[index]),
                    onDelete: () => onDeleteTask(tasks[index]),
                    onMoveToToday: () => onMoveToToday(tasks[index]),
                  ),
                ),
                child: DrawerTaskCard(
                  task: tasks[index],
                  goalName: goalNameFor(tasks[index].goalId),
                  isBusy: isTaskPending(tasks[index].id),
                  wasMovedFromToday: wasTaskMovedBackToQueue(tasks[index].id),
                  onTap: () => onTapTask(tasks[index]),
                  onEdit: () => onEditTask(tasks[index]),
                  onDelete: () => onDeleteTask(tasks[index]),
                  onMoveToToday: () => onMoveToToday(tasks[index]),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class DrawerTaskCard extends StatelessWidget {
  const DrawerTaskCard({
    super.key,
    required this.task,
    required this.goalName,
    required this.isBusy,
    required this.wasMovedFromToday,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.onMoveToToday,
    this.dragging = false,
  });

  final Task task;
  final String goalName;
  final bool isBusy;
  final bool wasMovedFromToday;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onMoveToToday;
  final bool dragging;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: dragging ? AppTheme.panel : AppTheme.panelAlt,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isBusy
                ? AppTheme.softBlue.withValues(alpha: 0.45)
                : dragging
                    ? AppTheme.neonPurple.withValues(alpha: 0.5)
                    : AppTheme.line,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dragging ? 0.30 : 0.16),
              blurRadius: dragging ? 28 : 18,
              offset: const Offset(0, 10),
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
                if (isBusy)
                  const _QueuePill(label: 'Syncing', color: AppTheme.softBlue),
                if (wasMovedFromToday)
                  const _QueuePill(
                    label: 'Back in Queue',
                    color: AppTheme.softBlue,
                  ),
                if (task.scheduledTime == null)
                  const _QueuePill(
                      label: 'Queue', color: AppTheme.electricViolet),
              ],
            ),
            if (isBusy || wasMovedFromToday || task.scheduledTime == null)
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
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${goalName.isEmpty ? 'Unassigned' : goalName} • ${task.duration} min',
                        style: const TextStyle(color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit task',
                  onPressed: isBusy ? null : onEdit,
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: AppTheme.textMuted,
                    size: 20,
                  ),
                ),
                IconButton(
                  tooltip: 'Delete task',
                  onPressed: isBusy ? null : onDelete,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Color(0xFFE57373),
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _MetaChip(
                  label: task.scheduledTime == null
                      ? 'Unscheduled'
                      : DateFormat('dd MMM, hh:mm a')
                          .format(task.scheduledTime!.toLocal()),
                ),
                _MetaChip(label: _priorityLabel(task.priority)),
                if (task.deadline != null)
                  _MetaChip(
                    label:
                        'Due ${DateFormat('dd MMM').format(task.deadline!.toLocal())}',
                  ),
                _MetaChip(label: task.status.toUpperCase()),
              ],
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: isBusy ? null : onMoveToToday,
                icon: const Icon(Icons.east_rounded, size: 18),
                label: const Text('Plan for Today'),
              ),
            ),
          ],
        ),
      ),
    );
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
}

class _QueuePill extends StatelessWidget {
  const _QueuePill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.24)),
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

class _QueueInsertTarget extends StatefulWidget {
  const _QueueInsertTarget({required this.onAccept});

  final Future<void> Function(TaskDragPayload payload) onAccept;

  @override
  State<_QueueInsertTarget> createState() => _QueueInsertTargetState();
}

class _QueueInsertTargetState extends State<_QueueInsertTarget> {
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
          height: _hovering ? 32 : 8,
          decoration: BoxDecoration(
            color: _hovering
                ? AppTheme.electricViolet.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: _hovering
                  ? AppTheme.electricViolet.withValues(alpha: 0.45)
                  : Colors.transparent,
            ),
          ),
        );
      },
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.panel,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.line),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppTheme.textPrimary,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}
