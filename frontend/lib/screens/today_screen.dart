import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/task_drag_payload.dart';
import '../models/task.dart';
import '../providers/igris_app_state.dart';
import '../screens/stats_screen.dart';
import '../theme/app_theme.dart';
import '../widgets/add_task_modal.dart';
import '../widgets/responsive_layout_wrapper.dart';
import '../widgets/section_panel.dart';
import '../widgets/task_card.dart';
import '../widgets/timeline_view.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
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
    final todayTasks = state.todayRemoteTasks;
    final currentTask = state.currentRemoteTask;

    Widget body;
    if (state.isLoadingRemoteTasks && !state.hasLoadedRemoteTasks) {
      body = const Center(child: CircularProgressIndicator());
    } else if (state.tasksError != null && todayTasks.isEmpty) {
      body = _ErrorState(
        message: state.tasksError!,
        onRetry: state.refreshRemoteTasks,
      );
    } else if (currentTask == null) {
      body = _EmptyState(onRefresh: state.refreshRemoteTasks);
    } else {
      final mobileContent = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TaskCard(
            task: currentTask,
            title: 'Current Task',
            subtitle: 'Live execution is synced from the backend.',
          ),
          const SizedBox(height: 20),
          SectionPanel(
            child: TimelineView(
              tasks: todayTasks,
              currentTaskId: currentTask.id,
              timerSnapshot: state.timerSnapshot,
              onTapTask: (task) => _showTaskDetails(
                context,
                task,
                state.remoteGoalNameFor(task.goalId),
              ),
              onCompleteTask: (task) => state.completeRemoteTask(task.id),
              onSkipTask: (task) => state.skipRemoteTask(task.id),
              onToggleAlarm: (task) => state.toggleTaskAlarm(task.id),
              onPlayPomodoro: state.playPomodoro,
              onPausePomodoro: state.pausePomodoro,
              onResetPomodoro: state.resetPomodoro,
              onSkipPomodoro: state.skipPomodoro,
              onInsertTask: (payload, insertIndex) =>
                  _handleTodayInsert(state, payload, insertIndex),
            ),
          ),
        ],
      );

      final desktopAside = Column(
        children: [
          TaskCard(
            task: currentTask,
            title: 'Current Task',
            subtitle: 'Execution is live. Protect the current block.',
          ),
          const SizedBox(height: 18),
          SectionPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Backend Sync',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 12),
                Text(
                  state.tasksError == null
                      ? 'Today is driven by the backend timeline and task state.'
                      : 'Last API error: ${state.tasksError}',
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 14),
                TextButton.icon(
                  onPressed: state.refreshRemoteTasks,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Refresh tasks'),
                ),
                TextButton.icon(
                  onPressed: state.rebuildSchedule,
                  icon: const Icon(Icons.auto_fix_high_rounded),
                  label: const Text('Rebuild schedule'),
                ),
              ],
            ),
          ),
        ],
      );

      body = ListView(
        padding: EdgeInsets.symmetric(
          horizontal: MediaQuery.sizeOf(context).width > 920 ? 36 : 20,
          vertical: 18,
        ),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Today',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.8,
                      ),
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
              IconButton(
                onPressed: state.refreshRemoteTasks,
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: AppTheme.textMuted,
                ),
                tooltip: 'Refresh tasks',
              ),
              IconButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const StatsScreen(),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.query_stats_rounded,
                  color: AppTheme.electricViolet,
                ),
                tooltip: 'Stats',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'You have ${state.remainingRemoteTasks} tasks remaining',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: AppTheme.textMuted,
                ),
          ),
          const SizedBox(height: 24),
          ResponsiveLayoutWrapper(
            mobile: mobileContent,
            desktopPrimary: SectionPanel(
              child: TimelineView(
                tasks: todayTasks,
                currentTaskId: currentTask.id,
                timerSnapshot: state.timerSnapshot,
                onTapTask: (task) => _showTaskDetails(
                  context,
                  task,
                  state.remoteGoalNameFor(task.goalId),
                ),
                onCompleteTask: (task) => state.completeRemoteTask(task.id),
                onSkipTask: (task) => state.skipRemoteTask(task.id),
                onToggleAlarm: (task) => state.toggleTaskAlarm(task.id),
                onPlayPomodoro: state.playPomodoro,
                onPausePomodoro: state.pausePomodoro,
                onResetPomodoro: state.resetPomodoro,
                onSkipPomodoro: state.skipPomodoro,
                onInsertTask: (payload, insertIndex) =>
                    _handleTodayInsert(state, payload, insertIndex),
              ),
            ),
            desktopSecondary: desktopAside,
          ),
          const SizedBox(height: 24),
        ],
      );
    }

    return body;
  }

  Future<void> _handleTodayInsert(
    IgrisAppState state,
    TaskDragPayload payload,
    int insertIndex,
  ) {
    switch (payload.source) {
      case TaskDragSource.today:
        return state.reorderTodayTasks(payload.sourceIndex, insertIndex);
      case TaskDragSource.queue:
        return state.moveQueueTaskToToday(
          taskId: payload.task.id,
          index: insertIndex,
        );
    }
  }

  static Future<void> _showTaskDetails(
    BuildContext context,
    Task task,
    String goalName,
  ) {
    final formatter = DateFormat('dd MMM yyyy, hh:mm a');

    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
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
            const SizedBox(height: 10),
            Text(
              'Goal: $goalName',
              style: const TextStyle(color: AppTheme.textMuted),
            ),
            const SizedBox(height: 6),
            Text(
              'Scheduled: ${task.scheduledTime == null ? 'Not scheduled today' : formatter.format(task.scheduledTime!.toLocal())}',
              style: const TextStyle(color: AppTheme.textMuted),
            ),
            const SizedBox(height: 6),
            Text(
              'Duration: ${task.duration} min • Priority ${task.priority}',
              style: const TextStyle(color: AppTheme.textMuted),
            ),
            const SizedBox(height: 6),
            Text(
              'Deadline: ${task.deadline == null ? 'None' : formatter.format(task.deadline!.toLocal())}',
              style: const TextStyle(color: AppTheme.textMuted),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: AppTheme.textMuted,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              'Could not load tasks',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.textMuted),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.task_alt_rounded,
              color: AppTheme.textMuted,
              size: 42,
            ),
            const SizedBox(height: 12),
            Text(
              'No tasks scheduled for today',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            const Text(
              'The backend returned an empty schedule.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textMuted),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onRefresh,
              child: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }
}
