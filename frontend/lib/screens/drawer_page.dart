import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/igris_app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/add_task_modal.dart';
import '../widgets/goal_card.dart';
import '../widgets/section_panel.dart';
import '../widgets/task_list.dart';
import '../widgets/today_timeline_horizontal.dart';

class DrawerPage extends StatefulWidget {
  const DrawerPage({super.key});

  @override
  State<DrawerPage> createState() => _DrawerPageState();
}

class _DrawerPageState extends State<DrawerPage> {
  bool _timelineHover = false;
  bool _queueHover = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<IgrisAppState>().loadRemoteTasks();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<IgrisAppState>();
    final isWide = MediaQuery.sizeOf(context).width > 1000;

    final header = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Queue',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.8,
                    ),
              ),
              const SizedBox(height: 8),
              const Text(
                'All tasks and goals',
                style: TextStyle(color: AppTheme.textMuted),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => AddTaskModal.show(context),
          icon: const Icon(
            Icons.add_rounded,
            color: AppTheme.electricViolet,
          ),
          tooltip: 'Create task',
        ),
      ],
    );

    final goalsSection = SectionPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Goals',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 146,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemBuilder: (context, index) =>
                  GoalCard(goal: state.goals[index]),
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemCount: state.goals.length,
            ),
          ),
        ],
      ),
    );

    final timelineSection = DragTarget<Task>(
      onWillAcceptWithDetails: (_) {
        setState(() => _timelineHover = true);
        return true;
      },
      onLeave: (_) => setState(() => _timelineHover = false),
      onAcceptWithDetails: (details) async {
        setState(() => _timelineHover = false);
        await context
            .read<IgrisAppState>()
            .assignRemoteTaskToToday(details.data.id);
      },
      builder: (context, candidateData, rejectedData) {
        final isActive = _timelineHover || candidateData.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: isActive ? AppTheme.electricViolet : AppTheme.line,
            ),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: AppTheme.neonPurple.withValues(alpha: 0.12),
                      blurRadius: 20,
                    ),
                  ]
                : null,
          ),
          child: SectionPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Today timeline',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                    ),
                    Text(
                      isActive ? 'Drop to plan today' : 'Drag tasks here',
                      style: TextStyle(
                        color: isActive
                            ? AppTheme.electricViolet
                            : AppTheme.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TodayTimelineHorizontal(
                  tasks: state.todayRemoteTasks,
                  enableDrag: true,
                  onTapTask: (task) => _showTaskDetails(
                    context,
                    task,
                    state.remoteGoalNameFor(task.goalId),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    final taskPoolSection = DragTarget<Task>(
      onWillAcceptWithDetails: (_) {
        setState(() => _queueHover = true);
        return true;
      },
      onLeave: (_) => setState(() => _queueHover = false),
      onAcceptWithDetails: (details) async {
        setState(() => _queueHover = false);
        await context
            .read<IgrisAppState>()
            .moveRemoteTaskToQueue(details.data.id);
      },
      builder: (context, candidateData, rejectedData) {
        final isActive = _queueHover || candidateData.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: isActive ? AppTheme.softBlue : Colors.transparent,
            ),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: AppTheme.softBlue.withValues(alpha: 0.12),
                      blurRadius: 20,
                    ),
                  ]
                : null,
          ),
          child: SectionPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Task pool',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: state.refreshRemoteTasks,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Refresh'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  isActive
                      ? 'Drop here to move a task back to the queue.'
                      : 'Long press and drag tasks between Queue and Today.',
                  style: const TextStyle(color: AppTheme.textMuted),
                ),
                const SizedBox(height: 16),
                TaskList(
                  tasks: state.queueRemoteTasks,
                  goalNameFor: state.remoteGoalNameFor,
                  onTapTask: (task) => _showTaskDetails(
                    context,
                    task,
                    state.remoteGoalNameFor(task.goalId),
                  ),
                  onEditTask: (task) => AddTaskModal.show(context, task: task),
                  onDeleteTask: (task) => _deleteTask(context, task),
                ),
              ],
            ),
          ),
        );
      },
    );

    return ListView(
      padding: EdgeInsets.fromLTRB(isWide ? 36 : 20, 18, isWide ? 36 : 20, 24),
      children: [
        header,
        const SizedBox(height: 22),
        goalsSection,
        const SizedBox(height: 18),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: taskPoolSection,
              ),
              const SizedBox(width: 18),
              Expanded(
                flex: 5,
                child: timelineSection,
              ),
            ],
          )
        else ...[
          timelineSection,
          const SizedBox(height: 18),
          taskPoolSection,
        ],
      ],
    );
  }

  Future<void> _deleteTask(BuildContext context, Task task) async {
    try {
      await context.read<IgrisAppState>().deleteRemoteTask(task.id);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not delete task')),
      );
    }
  }

  static Future<void> _showTaskDetails(
    BuildContext context,
    Task task,
    String goalName,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTheme.panel,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border.all(color: AppTheme.line),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              task.title,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
            Text(
              'Goal: $goalName',
              style: const TextStyle(color: AppTheme.textMuted),
            ),
            const SizedBox(height: 6),
            Text(
              'Duration: ${task.duration} min',
              style: const TextStyle(color: AppTheme.textMuted),
            ),
            const SizedBox(height: 6),
            Text(
              'Scheduled: ${task.scheduledTime == null ? 'Unscheduled' : DateFormat('dd MMM yyyy, hh:mm a').format(task.scheduledTime!.toLocal())}',
              style: const TextStyle(color: AppTheme.textMuted),
            ),
            const SizedBox(height: 18),
          ],
        ),
      ),
    );
  }
}
