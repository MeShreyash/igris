import 'package:flutter/foundation.dart';

import '../models/igris_goal.dart';
import '../models/goal_breakdown.dart';
import '../models/task.dart';
import '../models/smart_nudge.dart';
import '../models/timeline_block.dart';
import '../models/timer_snapshot.dart';
import '../services/api_service.dart';
import '../services/timer/timer_service.dart';

class IgrisAppState extends ChangeNotifier {
  IgrisAppState({ApiService? apiService})
      : _apiService = apiService ?? ApiService() {
    _timerService = IgrisTimerService(
      onChanged: (snapshot) {
        _timerSnapshot = snapshot;
        notifyListeners();
      },
      onCompleted: (snapshot) {
        _timerSnapshot = snapshot;
        if (snapshot.completedPomodoros > 0) {
          _hasCompletedFocusSession = true;
        }
        notifyListeners();
      },
    );
  }

  final ApiService _apiService;
  late final IgrisTimerService _timerService;

  List<IgrisGoal> _goals = const [];
  List<Task> _remoteTasks = const [];
  int _selectedTabIndex = 0;
  bool _isLoadingRemoteTasks = false;
  bool _hasLoadedRemoteTasks = false;
  bool _isSyncingTimeline = false;
  String? _tasksError;
  String? _timelineNotice;
  int _timelineNoticeVersion = 0;
  TimerSnapshot _timerSnapshot = const TimerSnapshot.idle();
  final Set<String> _pendingTaskIds = <String>{};
  final Set<String> _resolvedTodayTaskIds = <String>{};
  final Set<String> _recentlyMovedBackToQueueTaskIds = <String>{};
  final Set<String> _recentlyUpdatedScheduleTaskIds = <String>{};
  final Set<String> _dismissedNudgeIds = <String>{};
  bool _isPomodoroSyncing = false;
  bool _hasCompletedFocusSession = false;

  List<IgrisGoal> get goals => List.unmodifiable(_goals);
  List<Task> get remoteTasks => List.unmodifiable(_remoteTasks);
  int get selectedTabIndex => _selectedTabIndex;
  bool get isLoadingRemoteTasks => _isLoadingRemoteTasks;
  bool get hasLoadedRemoteTasks => _hasLoadedRemoteTasks;
  bool get isSyncingTimeline => _isSyncingTimeline;
  String? get tasksError => _tasksError;
  String? get timelineNotice => _timelineNotice;
  int get timelineNoticeVersion => _timelineNoticeVersion;
  TimerSnapshot get timerSnapshot => _timerSnapshot;
  Set<String> get pendingTaskIds => Set.unmodifiable(_pendingTaskIds);
  Set<String> get recentlyMovedBackToQueueTaskIds =>
      Set.unmodifiable(_recentlyMovedBackToQueueTaskIds);
  Set<String> get recentlyUpdatedScheduleTaskIds =>
      Set.unmodifiable(_recentlyUpdatedScheduleTaskIds);
  bool get isPomodoroSyncing => _isPomodoroSyncing;
  bool get hasActiveFocusSession => _timerSnapshot.hasActiveTask;

  List<SmartNudge> smartNudgesFor(SmartNudgePlacement placement) {
    if (_tasksError != null) {
      return const [];
    }
    final nudges = <SmartNudge>[];
    final pendingToday =
        todayRemoteTasks.where((task) => task.isPending || task.isInProgress);
    final pendingQueue = queueRemoteTasks.where((task) => task.isPending);
    final skippedCount = _remoteTasks.where((task) => task.isSkipped).length;
    final plannedMinutes =
        pendingToday.fold<int>(0, (total, task) => total + task.duration);

    if (placement == SmartNudgePlacement.today &&
        pendingToday.isNotEmpty &&
        !hasActiveFocusSession) {
      nudges.add(
        const SmartNudge(
          id: 'start_now',
          message: 'Start your next task?',
          tone: SmartNudgeTone.focus,
          actionLabel: 'Start',
        ),
      );
    }
    if (placement == SmartNudgePlacement.today &&
        pendingToday.isEmpty &&
        pendingQueue.isNotEmpty) {
      nudges.add(
        const SmartNudge(
          id: 'empty_today',
          message: 'Plan one task for today to build momentum.',
          tone: SmartNudgeTone.planning,
          actionLabel: 'Plan one',
        ),
      );
    }
    if ((placement == SmartNudgePlacement.today ||
            placement == SmartNudgePlacement.queue ||
            placement == SmartNudgePlacement.stats) &&
        (plannedMinutes >= 420 ||
            _recentlyMovedBackToQueueTaskIds.isNotEmpty)) {
      nudges.add(
        const SmartNudge(
          id: 'overload',
          message: 'Today looks full. Keep only the important tasks.',
          tone: SmartNudgeTone.caution,
          actionLabel: 'Review Queue',
        ),
      );
    }
    if ((placement == SmartNudgePlacement.today ||
            placement == SmartNudgePlacement.queue ||
            placement == SmartNudgePlacement.stats) &&
        skippedCount >= 2) {
      nudges.add(
        const SmartNudge(
          id: 'skipped_tasks',
          message:
              'You skipped a few tasks. Want to make the rest of today lighter?',
          tone: SmartNudgeTone.caution,
          actionLabel: 'Review Queue',
        ),
      );
    }
    if (placement == SmartNudgePlacement.today && _hasCompletedFocusSession) {
      nudges.add(
        const SmartNudge(
          id: 'focus_momentum',
          message: 'Good focus session. Continue with the next task?',
          tone: SmartNudgeTone.focus,
          actionLabel: 'Continue',
        ),
      );
    }
    return nudges
        .where((nudge) => !_dismissedNudgeIds.contains(nudge.id))
        .take(2)
        .toList();
  }

  void dismissSmartNudge(String id) {
    _dismissedNudgeIds.add(id);
    notifyListeners();
  }

  Future<void> performSmartNudgeAction(SmartNudge nudge) async {
    _dismissedNudgeIds.add(nudge.id);
    switch (nudge.id) {
      case 'start_now':
        final task = currentRemoteTask;
        if (task != null) {
          await playPomodoro(task);
        }
        return;
      case 'focus_momentum':
        final task = nextRemoteTask ?? currentRemoteTask;
        if (task != null) {
          if (hasActiveFocusSession) {
            await resetPomodoro(syncBackend: true, preserveNotice: true);
          }
          await playPomodoro(task);
        }
        _hasCompletedFocusSession = false;
        return;
      case 'empty_today':
        final task = queueRemoteTasks.cast<Task?>().firstWhere(
              (item) => item?.isPending ?? false,
              orElse: () => null,
            );
        if (task != null) {
          await moveQueueTaskToToday(taskId: task.id, index: 0);
        }
        return;
      case 'overload':
      case 'skipped_tasks':
        selectTab(1);
        return;
    }
  }

  bool wasTaskMovedBackToQueue(String taskId) =>
      _recentlyMovedBackToQueueTaskIds.contains(taskId);

  bool didTaskScheduleChange(String taskId) =>
      _recentlyUpdatedScheduleTaskIds.contains(taskId);

  List<Task> get todayRemoteTasks =>
      _remoteTasks.where(_isVisibleTodayTask).toList()
        ..sort(_compareRemoteTasks);

  List<Task> get resolvedTodayRemoteTasks =>
      _remoteTasks.where(_isVisibleResolvedTodayTask).toList()
        ..sort(_compareResolvedTasks);

  List<Task> get queueRemoteTasks =>
      _remoteTasks.where(_isVisibleQueueTask).toList()
        ..sort(_compareRemoteTasks);

  int get remainingRemoteTasks => todayRemoteTasks
      .where((task) => !task.isCompleted && !task.isSkipped)
      .length;

  Task? get currentRemoteTask {
    final today = todayRemoteTasks;
    if (today.isEmpty) {
      return null;
    }
    final activeTaskId = _timerSnapshot.taskId;
    if (activeTaskId != null) {
      for (final task in today) {
        if (task.id == activeTaskId) {
          return task;
        }
      }
    }
    for (final task in today) {
      if (!task.isCompleted && !task.isSkipped) {
        return task;
      }
    }
    return today.first;
  }

  String? get activeRemoteTaskId =>
      _timerSnapshot.taskId ?? currentRemoteTask?.id;

  Task? get nextRemoteTask {
    final currentId = currentRemoteTask?.id;
    if (currentId == null) {
      return null;
    }
    final tasks = todayRemoteTasks
        .where((task) => !task.isCompleted && !task.isSkipped)
        .toList();
    final currentIndex = tasks.indexWhere((task) => task.id == currentId);
    if (currentIndex < 0 || currentIndex + 1 >= tasks.length) {
      return null;
    }
    return tasks[currentIndex + 1];
  }

  bool isTaskPending(String taskId) => _pendingTaskIds.contains(taskId);

  Task? remoteTaskById(String taskId) {
    for (final task in _remoteTasks) {
      if (task.id == taskId) {
        return task;
      }
    }
    return null;
  }

  void selectTab(int index) {
    _selectedTabIndex = index;
    notifyListeners();
  }

  Future<void> loadRemoteTasks({
    bool forceRefresh = false,
    List<TimelineBlock>? timelineBlocks,
  }) async {
    if (_isLoadingRemoteTasks) {
      return;
    }
    if (_hasLoadedRemoteTasks && !forceRefresh) {
      return;
    }

    _isLoadingRemoteTasks = true;
    _tasksError = null;
    notifyListeners();

    try {
      await _reloadRemoteData(timelineBlocks: timelineBlocks);
      _hasLoadedRemoteTasks = true;
    } catch (error) {
      _tasksError = _friendlyErrorMessage(
        error,
        fallbackMessage: 'Could not load tasks',
      );
      debugPrint('loadRemoteTasks error: $error');
    } finally {
      _isLoadingRemoteTasks = false;
      notifyListeners();
    }
  }

  Future<void> refreshRemoteTasks() async {
    await loadRemoteTasks(forceRefresh: true);
  }

  Future<void> refreshRemoteTasksWithTimeline(
    List<TimelineBlock> timelineBlocks,
  ) async {
    await loadRemoteTasks(
      forceRefresh: true,
      timelineBlocks: timelineBlocks,
    );
  }

  Future<void> rebuildSchedule() async {
    _isSyncingTimeline = true;
    notifyListeners();
    try {
      final timelineBlocks = await _apiService.rebuildSchedule();
      await refreshRemoteTasksWithTimeline(timelineBlocks);
      _pushTimelineNotice(_buildScheduleNotice());
    } catch (error) {
      await _handleSyncError(
        error,
        fallbackMessage: 'Could not rebuild the schedule',
      );
      debugPrint('rebuildSchedule error: $error');
      notifyListeners();
    } finally {
      _isSyncingTimeline = false;
      notifyListeners();
    }
  }

  Future<void> completeRemoteTask(String id) async {
    if (_pendingTaskIds.contains(id)) {
      return;
    }
    final previousTasks = _cloneTasks(_remoteTasks);
    final previousTimer = _timerSnapshot;
    _stopTimerForTaskIfNeeded(id);
    _pendingTaskIds.add(id);
    _resolvedTodayTaskIds.add(id);
    _markTaskCompletedLocally(id);
    notifyListeners();

    try {
      await _apiService.updateTask(
        id: id,
        status: 'COMPLETED',
        todayOrder: null,
        queueOrder: null,
      );
      await _syncScheduleAfterMutation(successMessage: 'Timeline updated');
    } catch (error) {
      _remoteTasks = previousTasks;
      _timerSnapshot = previousTimer;
      _tasksError = _friendlyErrorMessage(
        error,
        fallbackMessage: 'Could not complete task',
      );
      debugPrint('completeRemoteTask error: $error');
      notifyListeners();
    } finally {
      if (_pendingTaskIds.remove(id)) {
        notifyListeners();
      }
    }
  }

  Future<void> skipRemoteTask(String id) async {
    if (_pendingTaskIds.contains(id)) {
      return;
    }
    final previousTasks = _cloneTasks(_remoteTasks);
    final previousTimer = _timerSnapshot;
    _stopTimerForTaskIfNeeded(id);
    _pendingTaskIds.add(id);
    _resolvedTodayTaskIds.add(id);
    _moveTaskToQueueLocally(id, queueRemoteTasks.length, markSkipped: true);
    notifyListeners();

    try {
      final queueIndex = queueRemoteTasks.indexWhere((task) => task.id == id);
      await _apiService.updateTask(
        id: id,
        status: 'SKIPPED',
        todayOrder: null,
        queueOrder: queueIndex < 0 ? queueRemoteTasks.length : queueIndex,
      );
      await _syncScheduleAfterMutation(successMessage: 'Timeline updated');
    } catch (error) {
      _remoteTasks = previousTasks;
      _timerSnapshot = previousTimer;
      _tasksError = _friendlyErrorMessage(
        error,
        fallbackMessage: 'Could not skip task',
      );
      debugPrint('skipRemoteTask error: $error');
      notifyListeners();
    } finally {
      if (_pendingTaskIds.remove(id)) {
        notifyListeners();
      }
    }
  }

  Future<void> toggleTaskAlarm(String id) async {
    if (_pendingTaskIds.contains(id)) {
      return;
    }
    final index = _remoteTasks.indexWhere((task) => task.id == id);
    if (index < 0) {
      return;
    }

    final current = _remoteTasks[index];
    _pendingTaskIds.add(id);
    _remoteTasks = [
      for (final task in _remoteTasks)
        if (task.id == id)
          task.copyWith(alarmEnabled: !task.alarmEnabled)
        else
          task,
    ];
    notifyListeners();

    try {
      await _apiService.updateTask(
        id: id,
        alarmEnabled: !current.alarmEnabled,
      );
    } catch (error) {
      _remoteTasks = [
        for (final task in _remoteTasks)
          if (task.id == id) current else task,
      ];
      _tasksError = _friendlyErrorMessage(
        error,
        fallbackMessage: 'Could not update alarm',
      );
      debugPrint('toggleTaskAlarm error: $error');
      notifyListeners();
    } finally {
      if (_pendingTaskIds.remove(id)) {
        notifyListeners();
      }
    }
  }

  Future<void> createRemoteTask({
    required String title,
    required int duration,
    required int priority,
    String? goalId,
    DateTime? deadline,
  }) async {
    try {
      await _apiService.createTask(
        title: title,
        duration: duration,
        priority: priority,
        goalId: goalId,
        deadline: deadline,
      );
      await _syncScheduleAfterMutation(successMessage: 'Today plan updated');
    } catch (error) {
      _tasksError = _friendlyErrorMessage(
        error,
        fallbackMessage: 'Could not create task',
      );
      debugPrint('createRemoteTask error: $error');
      notifyListeners();
      rethrow;
    }
  }

  Future<void> updateRemoteTask({
    required String id,
    String? title,
    int? duration,
    int? priority,
    String? goalId,
    String? status,
    DateTime? deadline,
    bool? alarmEnabled,
    int? todayOrder,
    int? queueOrder,
  }) async {
    try {
      await _apiService.updateTask(
        id: id,
        title: title,
        duration: duration,
        priority: priority,
        goalId: goalId,
        status: status,
        deadline: deadline,
        alarmEnabled: alarmEnabled,
        todayOrder: todayOrder,
        queueOrder: queueOrder,
      );
      await _syncScheduleAfterMutation(successMessage: 'Today plan updated');
    } catch (error) {
      _tasksError = _friendlyErrorMessage(
        error,
        fallbackMessage: 'Could not update task',
      );
      debugPrint('updateRemoteTask error: $error');
      notifyListeners();
      rethrow;
    }
  }

  Future<void> deleteRemoteTask(String id) async {
    if (_pendingTaskIds.contains(id)) {
      return;
    }
    final wasActiveTimer = _timerSnapshot.taskId == id;
    if (wasActiveTimer) {
      _timerService.stop();
      _timerSnapshot = _timerService.snapshot;
    }
    _resolvedTodayTaskIds.remove(id);
    try {
      await _apiService.deleteTask(id);
      await _syncScheduleAfterMutation(successMessage: 'Timeline updated');
    } catch (error) {
      _tasksError = _friendlyErrorMessage(
        error,
        fallbackMessage: 'Could not delete task',
      );
      debugPrint('deleteRemoteTask error: $error');
      notifyListeners();
      rethrow;
    }
  }

  Future<void> createRemoteGoal({
    required String name,
    required int priority,
  }) async {
    try {
      await _apiService.createGoal(name: name, priority: priority);
      await refreshRemoteTasks();
    } catch (error) {
      _tasksError = _friendlyErrorMessage(
        error,
        fallbackMessage: 'Could not create goal',
      );
      debugPrint('createRemoteGoal error: $error');
      notifyListeners();
      rethrow;
    }
  }

  Future<GoalBreakdown> previewGoalBreakdown(
    String goalId, {
    String? description,
  }) {
    return _apiService.previewGoalBreakdown(
      goalId: goalId,
      description: description,
    );
  }

  Future<int> createGoalBreakdownTasks(
    String goalId, {
    String? description,
  }) async {
    final tasks = await _apiService.materializeGoalBreakdown(
      goalId: goalId,
      description: description,
    );
    await refreshRemoteTasks();
    _pushTimelineNotice(
      tasks.isEmpty
          ? 'Suggested tasks already exist in Queue'
          : '${tasks.length} suggested tasks added to Queue',
    );
    return tasks.length;
  }

  Future<void> reorderTodayTasks(int oldIndex, int newIndex) async {
    final previousTasks = _cloneTasks(_remoteTasks);
    final today = [...todayRemoteTasks];
    if (oldIndex < 0 || oldIndex >= today.length) {
      return;
    }
    if (_pendingTaskIds.contains(today[oldIndex].id)) {
      return;
    }
    final targetIndex = newIndex.clamp(0, today.length);
    final moved = today.removeAt(oldIndex);
    today.insert(targetIndex > oldIndex ? targetIndex - 1 : targetIndex, moved);
    _pendingTaskIds.addAll(today.map((task) => task.id));
    _applyLocalCollections(today: today, queue: queueRemoteTasks);
    notifyListeners();

    try {
      await _persistOrdering(today: today, queue: queueRemoteTasks);
      await _syncScheduleAfterMutation(successMessage: 'Timeline updated');
    } catch (error) {
      _remoteTasks = previousTasks;
      _tasksError = _friendlyErrorMessage(
        error,
        fallbackMessage: 'Could not reorder Today tasks',
      );
      debugPrint('reorderTodayTasks error: $error');
      notifyListeners();
    } finally {
      _pendingTaskIds.removeAll(today.map((task) => task.id));
      notifyListeners();
    }
  }

  Future<void> reorderQueueTasks(int oldIndex, int newIndex) async {
    final previousTasks = _cloneTasks(_remoteTasks);
    final queue = [...queueRemoteTasks];
    if (oldIndex < 0 || oldIndex >= queue.length) {
      return;
    }
    if (_pendingTaskIds.contains(queue[oldIndex].id)) {
      return;
    }
    final targetIndex = newIndex.clamp(0, queue.length);
    final moved = queue.removeAt(oldIndex);
    queue.insert(targetIndex > oldIndex ? targetIndex - 1 : targetIndex, moved);
    _pendingTaskIds.addAll(queue.map((task) => task.id));
    _applyLocalCollections(today: todayRemoteTasks, queue: queue);
    notifyListeners();

    try {
      await _persistOrdering(today: todayRemoteTasks, queue: queue);
      await refreshRemoteTasks();
    } catch (error) {
      _remoteTasks = previousTasks;
      _tasksError = _friendlyErrorMessage(
        error,
        fallbackMessage: 'Could not reorder Queue tasks',
      );
      debugPrint('reorderQueueTasks error: $error');
      notifyListeners();
    } finally {
      _pendingTaskIds.removeAll(queue.map((task) => task.id));
      notifyListeners();
    }
  }

  Future<void> moveQueueTaskToToday({
    required String taskId,
    required int index,
  }) async {
    if (_pendingTaskIds.contains(taskId)) {
      return;
    }
    final previousTasks = _cloneTasks(_remoteTasks);
    final today = [...todayRemoteTasks];
    final queue = [...queueRemoteTasks];
    final sourceIndex = queue.indexWhere((task) => task.id == taskId);
    if (sourceIndex < 0) {
      return;
    }

    final task = queue.removeAt(sourceIndex).copyWith(status: 'pending');
    _resolvedTodayTaskIds.remove(taskId);
    _pendingTaskIds.add(taskId);
    today.insert(index.clamp(0, today.length), task);
    _applyLocalCollections(today: today, queue: queue);
    notifyListeners();

    try {
      await _persistOrdering(today: today, queue: queue);
      await _syncScheduleAfterMutation(successMessage: 'Today plan updated');
    } catch (error) {
      _remoteTasks = previousTasks;
      _tasksError = _friendlyErrorMessage(
        error,
        fallbackMessage: 'Could not move task into Today',
      );
      debugPrint('moveQueueTaskToToday error: $error');
      notifyListeners();
    } finally {
      if (_pendingTaskIds.remove(taskId)) {
        notifyListeners();
      }
    }
  }

  Future<void> moveTodayTaskToQueue({
    required String taskId,
    required int index,
  }) async {
    if (_pendingTaskIds.contains(taskId)) {
      return;
    }
    final previousTasks = _cloneTasks(_remoteTasks);
    final today = [...todayRemoteTasks];
    final queue = [...queueRemoteTasks];
    final sourceIndex = today.indexWhere((task) => task.id == taskId);
    if (sourceIndex < 0) {
      return;
    }

    final task = today.removeAt(sourceIndex).copyWith(scheduledTime: null);
    _pendingTaskIds.add(taskId);
    queue.insert(index.clamp(0, queue.length), task);
    _applyLocalCollections(today: today, queue: queue);
    notifyListeners();

    try {
      await _persistOrdering(today: today, queue: queue);
      await _syncScheduleAfterMutation(
        successMessage: 'Task moved back to Queue. Timeline updated',
        allowMovedToQueueNotice: false,
      );
    } catch (error) {
      _remoteTasks = previousTasks;
      _tasksError = _friendlyErrorMessage(
        error,
        fallbackMessage: 'Could not move task back to Queue',
      );
      debugPrint('moveTodayTaskToQueue error: $error');
      notifyListeners();
    } finally {
      if (_pendingTaskIds.remove(taskId)) {
        notifyListeners();
      }
    }
  }

  Future<void> playPomodoro(Task task) async {
    if (_pendingTaskIds.contains(task.id) || _isPomodoroSyncing) {
      return;
    }
    final activeTaskId = _timerSnapshot.taskId;
    final wasPausedSameTask =
        _timerSnapshot.isPaused && activeTaskId == task.id;

    try {
      _isPomodoroSyncing = true;
      notifyListeners();
      if (activeTaskId != null && activeTaskId != task.id) {
        _timerService.stop();
        _timerSnapshot = _timerService.snapshot;
        notifyListeners();
        await _apiService.stopPomodoro(
          activeTaskId,
          endedAt: DateTime.now().toUtc(),
        );
      }

      if (wasPausedSameTask) {
        _timerService.resume();
      } else {
        _timerService.start(
          durationMinutes: 25,
          taskId: task.id,
          taskTitle: task.title,
          isPomodoro: true,
        );
      }
      _timerSnapshot = _timerService.snapshot;
      notifyListeners();
      await _apiService.startPomodoro(task.id, isBreak: false);
    } catch (error) {
      _timerService.stop();
      _timerSnapshot = _timerService.snapshot;
      _tasksError = _friendlyErrorMessage(
        error,
        fallbackMessage: 'Could not start focus session',
      );
      debugPrint('playPomodoro error: $error');
      notifyListeners();
    } finally {
      _isPomodoroSyncing = false;
      notifyListeners();
    }
  }

  Future<void> pausePomodoro() async {
    final taskId = _timerSnapshot.taskId;
    if (taskId == null || !_timerSnapshot.isRunning || _isPomodoroSyncing) {
      return;
    }

    _timerService.pause();
    _timerSnapshot = _timerService.snapshot;
    notifyListeners();

    try {
      _isPomodoroSyncing = true;
      notifyListeners();
      await _apiService.stopPomodoro(taskId, endedAt: DateTime.now().toUtc());
    } catch (error) {
      _tasksError = _friendlyErrorMessage(
        error,
        fallbackMessage: 'Could not pause focus session',
      );
      debugPrint('pausePomodoro error: $error');
      notifyListeners();
    } finally {
      _isPomodoroSyncing = false;
      notifyListeners();
    }
  }

  Future<void> resetPomodoro({
    bool syncBackend = true,
    bool preserveNotice = false,
  }) async {
    final taskId = _timerSnapshot.taskId;
    final hadTimer = taskId != null;
    if (_isPomodoroSyncing) {
      return;
    }
    _timerService.stop();
    _timerSnapshot = _timerService.snapshot;
    notifyListeners();

    if (!syncBackend || !hadTimer) {
      return;
    }

    try {
      _isPomodoroSyncing = true;
      notifyListeners();
      await _apiService.stopPomodoro(taskId, endedAt: DateTime.now().toUtc());
      if (!preserveNotice) {
        _pushTimelineNotice('Focus session reset');
      }
    } catch (error) {
      _tasksError = _friendlyErrorMessage(
        error,
        fallbackMessage: 'Could not reset focus session',
      );
      debugPrint('resetPomodoro error: $error');
      notifyListeners();
    } finally {
      _isPomodoroSyncing = false;
      notifyListeners();
    }
  }

  Future<void> skipPomodoro() async {
    await resetPomodoro(syncBackend: true, preserveNotice: true);
    _pushTimelineNotice('Focus block skipped. Timeline updated');
    await rebuildSchedule();
  }

  String remoteGoalNameFor(String? goalId) {
    for (final goal in _goals) {
      if (goal.id == goalId) {
        return goal.name;
      }
    }
    return 'Unassigned';
  }

  void _syncRemoteData({
    required List<Task> tasks,
    required List<IgrisGoal> goals,
    required List<TimelineBlock> blocks,
  }) {
    final previousTasks = _remoteTasks;
    final previousTodayTaskIds =
        todayRemoteTasks.map((task) => task.id).toSet();
    final normalizedBlocks = _normalizeTimelineBlocks(blocks);
    final scheduleByTaskId = <String, DateTime>{};
    final scheduleEndByTaskId = <String, DateTime>{};
    for (final block in normalizedBlocks) {
      final taskId = block.taskId;
      if (taskId == null) {
        continue;
      }
      final existing = scheduleByTaskId[taskId];
      if (existing == null || block.startTime.isBefore(existing)) {
        scheduleByTaskId[taskId] = block.startTime;
        scheduleEndByTaskId[taskId] = block.endTime;
      }
    }

    final nextTasks = tasks
        .map((task) => task.copyWith(
              scheduledTime: scheduleByTaskId[task.id],
              scheduledEndTime: scheduleEndByTaskId[task.id],
            ))
        .toList()
      ..sort(_compareRemoteTasks);
    _remoteTasks = nextTasks;
    _goals = [...goals]
      ..sort((left, right) => left.priority.compareTo(right.priority));
    _recentlyMovedBackToQueueTaskIds
      ..clear()
      ..addAll(_detectMovedBackToQueue(
        previousTasks: previousTasks,
        previousTodayTaskIds: previousTodayTaskIds,
        nextTasks: nextTasks,
      ));
    _recentlyUpdatedScheduleTaskIds
      ..clear()
      ..addAll(_detectUpdatedScheduleTimes(
        previousTasks: previousTasks,
        nextTasks: nextTasks,
      ));
    _tasksError = null;
    _reconcileTimerWithTasks();
  }

  Future<void> _reloadRemoteData({
    List<TimelineBlock>? timelineBlocks,
  }) async {
    final results = await Future.wait([
      _apiService.getTasks(),
      _apiService.getGoals(),
      if (timelineBlocks == null)
        _apiService.getTimelineToday()
      else
        Future<List<TimelineBlock>>.value(timelineBlocks),
    ]);

    _syncRemoteData(
      tasks: results[0] as List<Task>,
      goals: results[1] as List<IgrisGoal>,
      blocks: results[2] as List<TimelineBlock>,
    );
  }

  Future<void> _persistOrdering({
    required List<Task> today,
    required List<Task> queue,
  }) async {
    final updates = <Map<String, dynamic>>[
      for (var index = 0; index < today.length; index++)
        {
          'id': today[index].id,
          'today_order': index,
          'queue_order': null,
        },
      for (var index = 0; index < queue.length; index++)
        {
          'id': queue[index].id,
          'today_order': null,
          'queue_order': index,
        },
    ];
    await _apiService.reorderTasks(updates);
  }

  Future<void> _syncScheduleAfterMutation({
    String successMessage = 'Timeline updated',
    bool allowMovedToQueueNotice = true,
  }) async {
    _isSyncingTimeline = true;
    notifyListeners();
    try {
      final timelineBlocks = await _apiService.rebuildSchedule();
      await refreshRemoteTasksWithTimeline(timelineBlocks);
      _pushTimelineNotice(
        _buildScheduleNotice(
          fallback: successMessage,
          allowMovedToQueueNotice: allowMovedToQueueNotice,
        ),
      );
    } catch (error) {
      await _handleSyncError(
        error,
        fallbackMessage: 'Could not update the timeline',
      );
    } finally {
      _isSyncingTimeline = false;
      notifyListeners();
    }
  }

  List<TimelineBlock> _normalizeTimelineBlocks(List<TimelineBlock> blocks) {
    final sorted = [...blocks]
      ..sort((left, right) => left.startTime.compareTo(right.startTime));
    final normalized = <TimelineBlock>[];
    DateTime? previousEnd;
    for (final block in sorted) {
      var start = block.startTime;
      var end = block.endTime;
      if (previousEnd != null && start.isBefore(previousEnd)) {
        final duration = end.difference(start);
        start = previousEnd;
        end = start.add(duration.isNegative ? Duration.zero : duration);
      }
      normalized.add(
        TimelineBlock(
          id: block.id,
          taskId: block.taskId,
          startTime: start,
          endTime: end,
          kind: block.kind,
        ),
      );
      previousEnd = end.isAfter(start) ? end : start;
    }
    return normalized;
  }

  void _applyLocalCollections({
    required List<Task> today,
    required List<Task> queue,
  }) {
    final excludedIds = {
      ...today.map((task) => task.id),
      ...queue.map((task) => task.id),
    };
    final preserved =
        _remoteTasks.where((task) => !excludedIds.contains(task.id));

    final base = DateTime.now();
    var cursor = DateTime(base.year, base.month, base.day, 8);
    final localToday = <Task>[];
    for (var index = 0; index < today.length; index++) {
      final task = today[index];
      localToday.add(
        task.copyWith(
          todayOrder: index,
          queueOrder: null,
          scheduledTime: cursor,
          scheduledEndTime: cursor.add(Duration(minutes: task.duration)),
          status: task.isSkipped ? 'pending' : task.status,
        ),
      );
      cursor = cursor.add(Duration(minutes: task.duration + 10));
    }

    final localQueue = <Task>[];
    for (var index = 0; index < queue.length; index++) {
      final task = queue[index];
      localQueue.add(
        task.copyWith(
          todayOrder: null,
          queueOrder: index,
          scheduledTime: null,
          scheduledEndTime: null,
        ),
      );
    }

    _remoteTasks = [
      ...localToday,
      ...localQueue,
      ...preserved.map((task) => task.copyWith(
            todayOrder: null,
            queueOrder: task.isCompleted ? null : task.queueOrder,
            scheduledTime: task.isCompleted ? null : task.scheduledTime,
          )),
    ]..sort(_compareRemoteTasks);
  }

  void _markTaskCompletedLocally(String id) {
    final completedAt = DateTime.now().toUtc();
    _remoteTasks = _remoteTasks
        .map(
          (task) => task.id == id
              ? task.copyWith(
                  status: 'completed',
                  completedAt: completedAt,
                  todayOrder: null,
                  queueOrder: null,
                  scheduledTime: null,
                  scheduledEndTime: null,
                )
              : task,
        )
        .toList()
      ..sort(_compareRemoteTasks);
  }

  void _moveTaskToQueueLocally(
    String id,
    int index, {
    required bool markSkipped,
  }) {
    final today = [...todayRemoteTasks]..removeWhere((task) => task.id == id);
    final queue = [...queueRemoteTasks];
    final taskIndex = _remoteTasks.indexWhere((task) => task.id == id);
    if (taskIndex < 0) {
      return;
    }

    final task = _remoteTasks[taskIndex].copyWith(
      status: markSkipped ? 'skipped' : _remoteTasks[taskIndex].status,
      scheduledTime: null,
      scheduledEndTime: null,
      todayOrder: null,
    );
    final existingQueueIndex = queue.indexWhere((item) => item.id == id);
    if (existingQueueIndex >= 0) {
      queue.removeAt(existingQueueIndex);
    }
    queue.insert(index.clamp(0, queue.length), task);
    _applyLocalCollections(today: today, queue: queue);
  }

  void _stopTimerForTaskIfNeeded(String taskId) {
    if (_timerSnapshot.taskId == taskId) {
      _timerService.stop();
      _timerSnapshot = _timerService.snapshot;
    }
  }

  void _reconcileTimerWithTasks() {
    final taskId = _timerSnapshot.taskId;
    if (taskId == null) {
      return;
    }
    Task? matchedTask;
    for (final task in _remoteTasks) {
      if (task.id == taskId) {
        matchedTask = task;
        break;
      }
    }
    if (matchedTask == null ||
        matchedTask.isCompleted ||
        matchedTask.isSkipped) {
      _timerService.stop();
      _timerSnapshot = _timerService.snapshot;
    }
  }

  List<Task> _cloneTasks(List<Task> tasks) => [
        for (final task in tasks) task.copyWith(),
      ];

  bool _isVisibleTodayTask(Task task) {
    if (task.isCompleted || task.isSkipped) {
      return false;
    }
    return task.todayOrder != null || task.scheduledTime != null;
  }

  bool _isVisibleQueueTask(Task task) {
    if (task.isCompleted) {
      return false;
    }
    return task.todayOrder == null && task.scheduledTime == null;
  }

  bool _isVisibleResolvedTodayTask(Task task) {
    if (!task.isCompleted && !task.isSkipped) {
      return false;
    }
    return _resolvedTodayTaskIds.contains(task.id);
  }

  Set<String> _detectMovedBackToQueue({
    required List<Task> previousTasks,
    required Set<String> previousTodayTaskIds,
    required List<Task> nextTasks,
  }) {
    final nextById = {for (final task in nextTasks) task.id: task};
    final moved = <String>{};
    for (final taskId in previousTodayTaskIds) {
      final previous = previousTasks.cast<Task?>().firstWhere(
            (task) => task?.id == taskId,
            orElse: () => null,
          );
      final next = nextById[taskId];
      if (previous == null || next == null) {
        continue;
      }
      if (_isVisibleQueueTask(next) && !next.isSkipped && !next.isCompleted) {
        moved.add(taskId);
      }
    }
    return moved;
  }

  Set<String> _detectUpdatedScheduleTimes({
    required List<Task> previousTasks,
    required List<Task> nextTasks,
  }) {
    final previousById = {for (final task in previousTasks) task.id: task};
    final changed = <String>{};
    for (final task in nextTasks) {
      if (!_isVisibleTodayTask(task)) {
        continue;
      }
      final previous = previousById[task.id];
      if (previous == null) {
        continue;
      }
      final startChanged = previous.scheduledTime != task.scheduledTime;
      final endChanged = previous.scheduledEndTime != task.scheduledEndTime;
      if (startChanged || endChanged) {
        changed.add(task.id);
      }
    }
    return changed;
  }

  int _compareRemoteTasks(Task left, Task right) {
    final leftTodayOrder = left.todayOrder;
    final rightTodayOrder = right.todayOrder;
    if (leftTodayOrder != null || rightTodayOrder != null) {
      if (leftTodayOrder == null) {
        return 1;
      }
      if (rightTodayOrder == null) {
        return -1;
      }
      return leftTodayOrder.compareTo(rightTodayOrder);
    }

    final leftTime = left.scheduledTime;
    final rightTime = right.scheduledTime;
    if (leftTime == null && rightTime == null) {
      final leftQueueOrder = left.queueOrder;
      final rightQueueOrder = right.queueOrder;
      if (leftQueueOrder != null || rightQueueOrder != null) {
        if (leftQueueOrder == null) {
          return 1;
        }
        if (rightQueueOrder == null) {
          return -1;
        }
        return leftQueueOrder.compareTo(rightQueueOrder);
      }
      return left.priority.compareTo(right.priority);
    }
    if (leftTime == null) {
      return 1;
    }
    if (rightTime == null) {
      return -1;
    }
    final byTime = leftTime.compareTo(rightTime);
    if (byTime != 0) {
      return byTime;
    }
    return left.priority.compareTo(right.priority);
  }

  int _compareResolvedTasks(Task left, Task right) {
    final leftTime = left.completedAt ?? left.scheduledTime ?? left.createdAt;
    final rightTime =
        right.completedAt ?? right.scheduledTime ?? right.createdAt;
    return rightTime.compareTo(leftTime);
  }

  void _pushTimelineNotice(String message) {
    _timelineNotice = message;
    _timelineNoticeVersion += 1;
  }

  String _buildScheduleNotice({
    String fallback = 'Timeline updated',
    bool allowMovedToQueueNotice = true,
  }) {
    if (allowMovedToQueueNotice &&
        _recentlyMovedBackToQueueTaskIds.isNotEmpty) {
      if (todayRemoteTasks.isEmpty) {
        return 'Today is full. Lower-priority tasks were moved to Queue.';
      }
      return 'Timeline updated. Some tasks moved back to Queue.';
    }
    if (_recentlyUpdatedScheduleTaskIds.isNotEmpty) {
      return 'Today plan updated';
    }
    return fallback;
  }

  Future<void> _handleSyncError(
    Object error, {
    required String fallbackMessage,
  }) async {
    _tasksError = _friendlyErrorMessage(
      error,
      fallbackMessage: fallbackMessage,
    );
    if (_isSchedulerBusy(error)) {
      _pushTimelineNotice(
        'Igris is updating your timeline. Please try again in a moment.',
      );
      try {
        await refreshRemoteTasks();
      } catch (_) {
        // Best-effort refetch only.
      }
    }
  }

  bool _isSchedulerBusy(Object error) =>
      error is ApiException && error.isSchedulerBusy;

  String _friendlyErrorMessage(
    Object error, {
    required String fallbackMessage,
  }) {
    if (error is ApiException) {
      if (error.isSchedulerBusy) {
        return 'Igris is updating your timeline. Please try again in a moment.';
      }
      return error.message;
    }
    return fallbackMessage;
  }

  @override
  void dispose() {
    _timerService.dispose();
    super.dispose();
  }
}
