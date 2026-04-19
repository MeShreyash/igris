import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';

class TodayTimelineHorizontal extends StatelessWidget {
  const TodayTimelineHorizontal({
    super.key,
    required this.tasks,
    required this.onTapTask,
    this.enableDrag = false,
  });

  final List<Task> tasks;
  final ValueChanged<Task> onTapTask;
  final bool enableDrag;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.panelAlt,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.line),
        ),
        child: const Text(
          'No tasks scheduled for today yet.',
          style: TextStyle(color: AppTheme.textMuted),
        ),
      );
    }

    return SizedBox(
      height: 108,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: tasks.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final task = tasks[index];
          final card = _TimelineItem(
            task: task,
            onTap: () => onTapTask(task),
          );

          if (!enableDrag) {
            return card;
          }

          return LongPressDraggable<Task>(
            data: task,
            delay: const Duration(milliseconds: 180),
            feedback: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Transform.scale(
                  scale: 1.03,
                  child: _TimelineItem(
                    task: task,
                    onTap: () {},
                    dragging: true,
                  ),
                ),
              ),
            ),
            childWhenDragging: Opacity(
              opacity: 0.34,
              child: card,
            ),
            child: card,
          );
        },
      ),
    );
  }
}

class _TimelineItem extends StatelessWidget {
  const _TimelineItem({
    required this.task,
    required this.onTap,
    this.dragging = false,
  });

  final Task task;
  final VoidCallback onTap;
  final bool dragging;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 180,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: dragging ? AppTheme.panel : AppTheme.panelAlt,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: dragging
                ? AppTheme.electricViolet.withValues(alpha: 0.55)
                : AppTheme.line,
          ),
          boxShadow: dragging
              ? [
                  BoxShadow(
                    color: AppTheme.neonPurple.withValues(alpha: 0.18),
                    blurRadius: 24,
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              task.scheduledTime == null
                  ? 'Unscheduled'
                  : DateFormat('hh:mm a').format(task.scheduledTime!.toLocal()),
              style: const TextStyle(
                color: AppTheme.electricViolet,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              task.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
