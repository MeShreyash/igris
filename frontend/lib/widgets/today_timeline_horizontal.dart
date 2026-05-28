import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/task.dart';
import '../models/task_drag_payload.dart';
import '../theme/app_theme.dart';

class TodayTimelineHorizontal extends StatelessWidget {
  const TodayTimelineHorizontal({
    super.key,
    required this.tasks,
    required this.onTapTask,
    required this.onInsertTask,
  });

  final List<Task> tasks;
  final ValueChanged<Task> onTapTask;
  final Future<void> Function(TaskDragPayload payload, int insertIndex)
      onInsertTask;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return DragTarget<TaskDragPayload>(
        onWillAcceptWithDetails: (_) => true,
        onAcceptWithDetails: (details) => onInsertTask(details.data, 0),
        builder: (context, candidateData, rejectedData) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.panelAlt,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: candidateData.isNotEmpty
                    ? AppTheme.electricViolet
                    : AppTheme.line,
              ),
            ),
            child: Text(
              candidateData.isNotEmpty
                  ? 'Drop here to schedule for today'
                  : 'No tasks scheduled for today yet.',
              style: const TextStyle(color: AppTheme.textMuted),
            ),
          );
        },
      );
    }

    return SizedBox(
      height: 122,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (var index = 0; index <= tasks.length; index++) ...[
            _HorizontalInsertTarget(
              onAccept: (payload) => onInsertTask(payload, index),
            ),
            if (index < tasks.length)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: LongPressDraggable<TaskDragPayload>(
                  data: TaskDragPayload(
                    task: tasks[index],
                    source: TaskDragSource.today,
                    sourceIndex: index,
                  ),
                  feedback: Material(
                    color: Colors.transparent,
                    child: SizedBox(
                      width: 180,
                      child: _TimelineItem(
                        task: tasks[index],
                        dragging: true,
                        onTap: () {},
                      ),
                    ),
                  ),
                  childWhenDragging: Opacity(
                    opacity: 0.28,
                    child: _TimelineItem(
                      task: tasks[index],
                      onTap: () => onTapTask(tasks[index]),
                    ),
                  ),
                  child: _TimelineItem(
                    task: tasks[index],
                    onTap: () => onTapTask(tasks[index]),
                  ),
                ),
              ),
          ],
        ],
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
                ? AppTheme.neonPurple.withValues(alpha: 0.5)
                : AppTheme.line,
          ),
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

class _HorizontalInsertTarget extends StatefulWidget {
  const _HorizontalInsertTarget({required this.onAccept});

  final Future<void> Function(TaskDragPayload payload) onAccept;

  @override
  State<_HorizontalInsertTarget> createState() =>
      _HorizontalInsertTargetState();
}

class _HorizontalInsertTargetState extends State<_HorizontalInsertTarget> {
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
          width: _hovering ? 26 : 12,
          margin: const EdgeInsets.only(right: 10),
          decoration: BoxDecoration(
            color: _hovering
                ? AppTheme.electricViolet.withValues(alpha: 0.16)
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
