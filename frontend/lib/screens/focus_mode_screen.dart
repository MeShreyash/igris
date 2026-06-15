import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/igris_app_state.dart';
import '../theme/app_theme.dart';

class FocusModeScreen extends StatefulWidget {
  const FocusModeScreen({
    super.key,
    required this.taskId,
  });

  final String taskId;

  static Future<void> show(BuildContext context, String taskId) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => FocusModeScreen(taskId: taskId),
      ),
    );
  }

  @override
  State<FocusModeScreen> createState() => _FocusModeScreenState();
}

class _FocusModeScreenState extends State<FocusModeScreen> {
  bool _isApplyingTaskAction = false;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<IgrisAppState>();
    final task = state.remoteTaskById(widget.taskId);
    final snapshot = state.timerSnapshot;
    final isFocusedTask = snapshot.taskId == widget.taskId;
    final isBusy = _isApplyingTaskAction ||
        state.isTaskPending(widget.taskId) ||
        state.isPomodoroSyncing;

    if (task == null || task.isCompleted || task.isSkipped) {
      return _FocusFinishedState(
        taskTitle: task?.title,
        onExit: () => Navigator.of(context).pop(),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topCenter,
            radius: 1.25,
            colors: [
              Color(0x263A579C),
              AppTheme.background,
              AppTheme.background,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _FocusHeader(
                isRunning: isFocusedTask && snapshot.isRunning,
                onExit: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        children: [
                          _FocusTaskIdentity(
                            task: task,
                            goalName: state.remoteGoalNameFor(task.goalId),
                          ),
                          const SizedBox(height: 38),
                          _FocusTimer(
                            remainingLabel: isFocusedTask
                                ? snapshot.remainingLabel
                                : '25:00',
                            phaseLabel: isFocusedTask
                                ? snapshot.phaseLabel
                                : 'Ready to focus',
                            progress: isFocusedTask ? snapshot.progress : 0,
                            isRunning: isFocusedTask && snapshot.isRunning,
                          ),
                          const SizedBox(height: 34),
                          _FocusControls(
                            isFocusedTask: isFocusedTask,
                            isRunning: isFocusedTask && snapshot.isRunning,
                            isPaused: isFocusedTask && snapshot.isPaused,
                            isBusy: isBusy,
                            onPlay: () => state.playPomodoro(task),
                            onPause: state.pausePomodoro,
                            onReset: state.resetPomodoro,
                          ),
                          const SizedBox(height: 30),
                          _ExecutionActions(
                            isBusy: isBusy,
                            onComplete: () => _complete(state, task),
                            onSkip: () => _skip(state, task),
                          ),
                          if (state.tasksError != null) ...[
                            const SizedBox(height: 18),
                            Text(
                              state.tasksError!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFFE57373),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _complete(IgrisAppState state, Task task) async {
    setState(() => _isApplyingTaskAction = true);
    await state.completeRemoteTask(task.id);
    if (!mounted) return;
    setState(() => _isApplyingTaskAction = false);
    if (state.remoteTaskById(task.id)?.isCompleted ?? true) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _skip(IgrisAppState state, Task task) async {
    setState(() => _isApplyingTaskAction = true);
    await state.skipRemoteTask(task.id);
    if (!mounted) return;
    setState(() => _isApplyingTaskAction = false);
    if (state.remoteTaskById(task.id)?.isSkipped ?? true) {
      Navigator.of(context).pop();
    }
  }
}

class _FocusHeader extends StatelessWidget {
  const _FocusHeader({
    required this.isRunning,
    required this.onExit,
  });

  final bool isRunning;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
      child: Row(
        children: [
          IconButton(
            onPressed: onExit,
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Exit Focus Mode',
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: (isRunning ? AppTheme.softBlue : AppTheme.textMuted)
                  .withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              isRunning ? 'Focus active' : 'Focus Mode',
              style: TextStyle(
                color: isRunning ? AppTheme.softBlue : AppTheme.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FocusTaskIdentity extends StatelessWidget {
  const _FocusTaskIdentity({
    required this.task,
    required this.goalName,
  });

  final Task task;
  final String goalName;

  @override
  Widget build(BuildContext context) {
    final scheduled = task.scheduledTime == null
        ? 'Unscheduled'
        : DateFormat('hh:mm a').format(task.scheduledTime!.toLocal());
    return Column(
      children: [
        Text(
          task.title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
              ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            _FocusMeta(icon: Icons.flag_outlined, label: goalName),
            _FocusMeta(icon: Icons.schedule_rounded, label: scheduled),
            _FocusMeta(
              icon: Icons.timelapse_rounded,
              label: '${task.duration} min',
            ),
          ],
        ),
      ],
    );
  }
}

class _FocusTimer extends StatelessWidget {
  const _FocusTimer({
    required this.remainingLabel,
    required this.phaseLabel,
    required this.progress,
    required this.isRunning,
  });

  final String remainingLabel;
  final String phaseLabel;
  final double progress;
  final bool isRunning;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 280,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: progress,
            strokeWidth: 8,
            backgroundColor: AppTheme.line,
            color: isRunning ? AppTheme.softBlue : AppTheme.electricViolet,
            strokeCap: StrokeCap.round,
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Text(
                    remainingLabel,
                    key: ValueKey(remainingLabel),
                    style: Theme.of(context).textTheme.displayMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -2,
                        ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  phaseLabel,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FocusControls extends StatelessWidget {
  const _FocusControls({
    required this.isFocusedTask,
    required this.isRunning,
    required this.isPaused,
    required this.isBusy,
    required this.onPlay,
    required this.onPause,
    required this.onReset,
  });

  final bool isFocusedTask;
  final bool isRunning;
  final bool isPaused;
  final bool isBusy;
  final VoidCallback onPlay;
  final VoidCallback onPause;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 12,
      children: [
        FilledButton.icon(
          onPressed: isBusy || isRunning ? null : onPlay,
          icon: Icon(isPaused ? Icons.play_arrow_rounded : Icons.play_circle),
          label: Text(isPaused ? 'Resume' : 'Start'),
        ),
        OutlinedButton.icon(
          onPressed: isBusy || !isRunning ? null : onPause,
          icon: const Icon(Icons.pause_rounded),
          label: const Text('Pause'),
        ),
        OutlinedButton.icon(
          onPressed: isBusy || !isFocusedTask ? null : onReset,
          icon: const Icon(Icons.replay_rounded),
          label: const Text('Reset'),
        ),
      ],
    );
  }
}

class _ExecutionActions extends StatelessWidget {
  const _ExecutionActions({
    required this.isBusy,
    required this.onComplete,
    required this.onSkip,
  });

  final bool isBusy;
  final VoidCallback onComplete;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: isBusy ? null : onSkip,
          icon: const Icon(Icons.skip_next_rounded),
          label: const Text('Skip task'),
        ),
        const SizedBox(width: 12),
        FilledButton.icon(
          onPressed: isBusy ? null : onComplete,
          icon: const Icon(Icons.check_rounded),
          label: const Text('Complete task'),
        ),
      ],
    );
  }
}

class _FocusMeta extends StatelessWidget {
  const _FocusMeta({required this.icon, required this.label});

  final IconData icon;
  final String label;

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
          Icon(icon, size: 15, color: AppTheme.textMuted),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(color: AppTheme.textMuted)),
        ],
      ),
    );
  }
}

class _FocusFinishedState extends StatelessWidget {
  const _FocusFinishedState({
    required this.taskTitle,
    required this.onExit,
  });

  final String? taskTitle;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_circle_outline_rounded,
                color: AppTheme.softBlue,
                size: 48,
              ),
              const SizedBox(height: 16),
              Text(
                taskTitle == null
                    ? 'This focus task is no longer available.'
                    : '$taskTitle is resolved.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: onExit, child: const Text('Return')),
            ],
          ),
        ),
      ),
    );
  }
}
