import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';

class TaskList extends StatelessWidget {
  const TaskList({
    super.key,
    required this.tasks,
    required this.goalNameFor,
    required this.onTapTask,
    required this.onEditTask,
    required this.onDeleteTask,
  });

  final List<Task> tasks;
  final String Function(String goalId) goalNameFor;
  final ValueChanged<Task> onTapTask;
  final ValueChanged<Task> onEditTask;
  final ValueChanged<Task> onDeleteTask;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return const Text(
        'The Drawer is quiet right now. Everything is already assigned.',
        style: TextStyle(color: AppTheme.textMuted),
      );
    }

    return Column(
      children: tasks
          .map(
            (task) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: LongPressDraggable<Task>(
                data: task,
                delay: const Duration(milliseconds: 180),
                feedback: Material(
                  color: Colors.transparent,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Transform.scale(
                      scale: 1.02,
                      child: DrawerTaskCard(
                        task: task,
                        goalName: goalNameFor(task.goalId),
                        onTap: () {},
                        onEdit: () {},
                        onDelete: () {},
                        dragging: true,
                      ),
                    ),
                  ),
                ),
                childWhenDragging: Opacity(
                  opacity: 0.34,
                  child: DrawerTaskCard(
                    task: task,
                    goalName: goalNameFor(task.goalId),
                    onTap: () => onTapTask(task),
                    onEdit: () => onEditTask(task),
                    onDelete: () => onDeleteTask(task),
                  ),
                ),
                child: DrawerTaskCard(
                  task: task,
                  goalName: goalNameFor(task.goalId),
                  onTap: () => onTapTask(task),
                  onEdit: () => onEditTask(task),
                  onDelete: () => onDeleteTask(task),
                ),
              ),
            ),
          )
          .toList(),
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
            const SizedBox(height: 14),
            const Text(
              'Long press and drag to place in Today.',
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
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
