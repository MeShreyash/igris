import 'package:flutter/foundation.dart';

import '../models/igris_goal.dart';
import '../models/task.dart';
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
  TimerSnapshot _timerSnapshot = const TimerSnapshot.idle();

  List<IgrisGoal> get goals => List.unmodifiable(_goals);
  List<Task> get remoteTasks => List.unmodifiable(_remoteTasks);
  int get selectedTabIndex => _selectedTabIndex;
  bool get isLoadingRemoteTasks => _isLoadingRemoteTasks;
  bool get hasLoadedRemoteTasks => _hasLoadedRemoteTasks;
  bool get isSyncingTimeline => _isSyncingTimeline;
  String? get tasksError => _tasksError;
  TimerSnapshot get timerSnapshot => _timerSnapshot;

  List<Task> get todayRemoteTasks =>
      _remoteTasks.where(_isVisibleTodayTask).toList()
        ..sort(_compareRemoteTasks);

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
    for (final task in today) {
      if (!task.isCompleted && !task.isSkipped) {
        return task;
      }
    }
    return today.first;
  }

  void selectTab(int index) {
    _selectedTabIndex = index;
    notifyListeners();
  }

  Future<void> loadRemoteTasks({bool forceRefresh = false}) async {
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
      final results = await Future.wait([
        _apiService.getTasks(),
        _apiService.getGoals(),
        _apiService.getTimelineToday(),
      ]);

      _syncRemoteData(
        tasks: results[0] as List<Task>,
        goals: results[1] as List<IgrisGoal>,
        blocks: results[2] as List<TimelineBlock>,
      );
      _hasLoadedRemoteTasks = true;
    } catch (error) {
      _tasksError = error.toString();
      debugPrint('loadRemoteTasks error: $error');
    } finally {
      _isLoadingRemoteTasks = false;
      notifyListeners();
    }
  }

  Future<void> refreshRemoteTasks() async {
    await loadRemoteTasks(forceRefresh: true);
  }

  Future<void> rebuildSchedule() async {
    _isSyncingTimeline = true;
    notifyListeners();
    try {
      await _apiService.rebuildSchedule();
      await refreshRemoteTasks();
    } catch (error) {
      _tasksError = error.toString();
      debugPrint('rebuildSchedule error: $error');
      notifyListeners();
    } finally {
      _isSyncingTimeline = false;
      notifyListeners();
    }
  }

  Future<void> completeRemoteTask(String id) async {
    final previousTasks = _cloneTasks(_remoteTasks);
    final previousTimer = _timerSnapshot;
    _stopTimerForTaskIfNeeded(id);
    _markTaskCompletedLocally(id);
    notifyListeners();

    try {
      await _apiService.updateTask(
        id: id,
        status: 'COMPLETED',
        todayOrder: null,
        queueOrder: null,
      );
      await _syncScheduleAfterMutation();
    } catch (error) {
      _remoteTasks = previousTasks;
      _timerSnapshot = previousTimer;
      _tasksError = error.toString();
      debugPrint('completeRemoteTask error: $error');
      notifyListeners();
    }
  }

  Future<void> skipRemoteTask(String id) async {
    final previousTasks = _cloneTasks(_remoteTasks);
    final previousTimer = _timerSnapshot;
    _stopTimerForTaskIfNeeded(id);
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
      await _syncScheduleAfterMutation();
    } catch (error) {
      _remoteTasks = previousTasks;
      _timerSnapshot = previousTimer;
      _tasksError = error.toString();
      debugPrint('skipRemoteTask error: $error');
      notifyListeners();
    }
  }

  Future<void> toggleTaskAlarm(String id) async {
    final index = _remoteTasks.indexWhere((task) => task.id == id);
    if (index < 0) {
      return;
    }

    final current = _remoteTasks[index];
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
      _tasksError = error.toString();
      debugPrint('toggleTaskAlarm error: $error');
      notifyListeners();
    }
  }

  Future<void> createRemoteTask({
    required String title,
    required int duration,
    required int priority,
    required String goalId,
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
      await _syncScheduleAfterMutation();
    } catch (error) {
      _tasksError = error.toString();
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
      await _syncScheduleAfterMutation();
    } catch (error) {
      _tasksError = error.toString();
      debugPrint('updateRemoteTask error: $error');
      notifyListeners();
      rethrow;
    }
  }

  Future<void> deleteRemoteTask(String id) async {
    final wasActiveTimer = _timerSnapshot.taskId == id;
    if (wasActiveTimer) {
      _timerService.stop();
      _timerSnapshot = _timerService.snapshot;
    }
    try {
      await _apiService.deleteTask(id);
      await _syncScheduleAfterMutation();
    } catch (error) {
      _tasksError = error.toString();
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
      _tasksError = error.toString();
      debugPrint('createRemoteGoal error: $error');
      notifyListeners();
      rethrow;
    }
  }

  Future<void> reorderTodayTasks(int oldIndex, int newIndex) async {
    final previousTasks = _cloneTasks(_remoteTasks);
    final today = [...todayRemoteTasks];
    if (oldIndex < 0 || oldIndex >= today.length) {
      return;
    }
    final targetIndex = newIndex.clamp(0, today.length);
    final moved = today.removeAt(oldIndex);
    today.insert(targetIndex > oldIndex ? targetIndex - 1 : targetIndex, moved);
    _applyLocalCollections(today: today, queue: queueRemoteTasks);
    notifyListeners();

    try {
      await _persistOrdering(today: today, queue: queueRemoteTasks);
      await _syncScheduleAfterMutation();
    } catch (error) {
      _remoteTasks = previousTasks;
      _tasksError = error.toString();
      debugPrint('reorderTodayTasks error: $error');
      notifyListeners();
    }
  }

  Future<void> reorderQueueTasks(int oldIndex, int newIndex) async {
    final previousTasks = _cloneTasks(_remoteTasks);
    final queue = [...queueRemoteTasks];
    if (oldIndex < 0 || oldIndex >= queue.length) {
      return;
    }
    final targetIndex = newIndex.clamp(0, queue.length);
    final moved = queue.removeAt(oldIndex);
    queue.insert(targetIndex > oldIndex ? targetIndex - 1 : targetIndex, moved);
    _applyLocalCollections(today: todayRemoteTasks, queue: queue);
    notifyListeners();

    try {
      await _persistOrdering(today: todayRemoteTasks, queue: queue);
      await refreshRemoteTasks();
    } catch (error) {
      _remoteTasks = previousTasks;
      _tasksError = error.toString();
      debugPrint('reorderQueueTasks error: $error');
      notifyListeners();
    }
  }

  Future<void> moveQueueTaskToToday({
    required String taskId,
    required int index,
  }) async {
    final previousTasks = _cloneTasks(_remoteTasks);
    final today = [...todayRemoteTasks];
    final queue = [...queueRemoteTasks];
    final sourceIndex = queue.indexWhere((task) => task.id == taskId);
    if (sourceIndex < 0) {
      return;
    }

    final task = queue.removeAt(sourceIndex).copyWith(status: 'pending');
    today.insert(index.clamp(0, today.length), task);
    _applyLocalCollections(today: today, queue: queue);
    notifyListeners();

    try {
      await _persistOrdering(today: today, queue: queue);
      await _syncScheduleAfterMutation();
    } catch (error) {
      _remoteTasks = previousTasks;
      _tasksError = error.toString();
      debugPrint('moveQueueTaskToToday error: $error');
      notifyListeners();
    }
  }

  Future<void> moveTodayTaskToQueue({
    required String taskId,
    required int index,
  }) async {
    final previousTasks = _cloneTasks(_remoteTasks);
    final today = [...todayRemoteTasks];
    final queue = [...queueRemoteTasks];
    final sourceIndex = today.indexWhere((task) => task.id == taskId);
    if (sourceIndex < 0) {
      return;
    }

    final task = today.removeAt(sourceIndex).copyWith(scheduledTime: null);
    queue.insert(index.clamp(0, queue.length), task);
    _applyLocalCollections(today: today, queue: queue);
    notifyListeners();

    try {
      await _persistOrdering(today: today, queue: queue);
      await _syncScheduleAfterMutation();
    } catch (error) {
      _remoteTasks = previousTasks;
      _tasksError = error.toString();
      debugPrint('moveTodayTaskToQueue error: $error');
      notifyListeners();
    }
  }

  Future<void> playPomodoro(Task task) async {
    final activeTaskId = _timerSnapshot.taskId;
    final wasPausedSameTask =
        _timerSnapshot.isPaused && activeTaskId == task.id;

    try {
      if (activeTaskId != null && activeTaskId != task.id) {
        await resetPomodoro(syncBackend: true);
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
      await _apiService.startPomodoro(task.id);
    } catch (error) {
      _timerService.stop();
      _timerSnapshot = _timerService.snapshot;
      _tasksError = error.toString();
      debugPrint('playPomodoro error: $error');
      notifyListeners();
    }
  }

  Future<void> pausePomodoro() async {
    final taskId = _timerSnapshot.taskId;
    if (taskId == null || !_timerSnapshot.isRunning) {
      return;
    }

    _timerService.pause();
    _timerSnapshot = _timerService.snapshot;
    notifyListeners();

    try {
      await _apiService.stopPomodoro(taskId, endedAt: DateTime.now().toUtc());
    } catch (error) {
      _tasksError = error.toString();
      debugPrint('pausePomodoro error: $error');
      notifyListeners();
    }
  }

  Future<void> resetPomodoro({bool syncBackend = true}) async {
    final taskId = _timerSnapshot.taskId;
    final hadTimer = taskId != null;
    _timerService.stop();
    _timerSnapshot = _timerService.snapshot;
    notifyListeners();

    if (!syncBackend || !hadTimer) {
      return;
    }

    try {
      await _apiService.stopPomodoro(taskId, endedAt: DateTime.now().toUtc());
      await refreshRemoteTasks();
    } catch (error) {
      _tasksError = error.toString();
      debugPrint('resetPomodoro error: $error');
      notifyListeners();
    }
  }

  Future<void> skipPomodoro() async {
    await resetPomodoro(syncBackend: true);
    await rebuildSchedule();
  }

  String remoteGoalNameFor(String goalId) {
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
    final scheduleByTaskId = <String, DateTime>{};
    for (final block in blocks) {
      final taskId = block.taskId;
      if (taskId == null) {
        continue;
      }
      final existing = scheduleByTaskId[taskId];
      if (existing == null || block.startTime.isBefore(existing)) {
        scheduleByTaskId[taskId] = block.startTime;
      }
    }

    _remoteTasks = tasks
        .map((task) => task.copyWith(
              scheduledTime: scheduleByTaskId[task.id],
            ))
        .toList()
      ..sort(_compareRemoteTasks);
    _goals = [...goals]
      ..sort((left, right) => left.priority.compareTo(right.priority));
    _tasksError = null;
    if (_timerSnapshot.taskId != null &&
        !_remoteTasks.any((task) => task.id == _timerSnapshot.taskId)) {
      _timerService.stop();
      _timerSnapshot = _timerService.snapshot;
    }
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

  Future<void> _syncScheduleAfterMutation() async {
    _isSyncingTimeline = true;
    notifyListeners();
    try {
      await _apiService.rebuildSchedule();
      await refreshRemoteTasks();
    } finally {
      _isSyncingTimeline = false;
      notifyListeners();
    }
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

  @override
  void dispose() {
    _timerService.dispose();
    super.dispose();
  }
}
