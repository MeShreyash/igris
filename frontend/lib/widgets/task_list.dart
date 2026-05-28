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
    required this.onTapTask,
    required this.onEditTask,
    required this.onDeleteTask,
    required this.onInsertTask,
  });

  final List<Task> tasks;
  final String Function(String goalId) goalNameFor;
  final ValueChanged<Task> onTapTask;
  final ValueChanged<Task> onEditTask;
  final ValueChanged<Task> onDeleteTask;
  final Future<void> Function(TaskDragPayload payload, int insertIndex)
      onInsertTask;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return const Text(
        'The queue is quiet right now. Everything is already assigned.',
        style: TextStyle(color: AppTheme.textMuted),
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
                      onTap: () {},
                      onEdit: () {},
                      onDelete: () {},
                      dragging: true,
                    ),
                  ),
                ),
                childWhenDragging: Opacity(
                  opacity: 0.25,
                  child: DrawerTaskCard(
                    task: tasks[index],
                    goalName: goalNameFor(tasks[index].goalId),
                    onTap: () => onTapTask(tasks[index]),
                    onEdit: () => onEditTask(tasks[index]),
                    onDelete: () => onDeleteTask(tasks[index]),
                  ),
                ),
                child: DrawerTaskCard(
                  task: tasks[index],
                  goalName: goalNameFor(tasks[index].goalId),
                  onTap: () => onTapTask(tasks[index]),
                  onEdit: () => onEditTask(tasks[index]),
                  onDelete: () => onDeleteTask(tasks[index]),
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
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    this.dragging = false,
  });

  final Task task;
  final String goalName;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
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
            color: dragging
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
                        '$goalName • ${task.duration} min',
                        style: const TextStyle(color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit task',
                  onPressed: onEdit,
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: AppTheme.textMuted,
                    size: 20,
                  ),
                ),
                IconButton(
                  tooltip: 'Delete task',
                  onPressed: onDelete,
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
                _MetaChip(label: 'P${task.priority}'),
                _MetaChip(label: task.status.toUpperCase()),
              ],
            ),
          ],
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
