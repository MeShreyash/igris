import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../models/assistant_intent.dart';
import '../models/assistant_result.dart';
import '../models/igris_goal.dart';
import '../models/igris_task.dart';
import '../models/notification_event.dart';
import '../models/task.dart' as api;
import '../models/timer_snapshot.dart';
import '../services/api_service.dart';
import '../services/notifications/notification_service.dart';
import '../services/timer/timer_service.dart';
import '../services/voice/intent_parser.dart';
import '../services/voice/mock_speech_service.dart';
import '../services/voice/speech_service.dart';
import '../services/voice/task_handlers.dart';

const _scheduledTimeUnchanged = Object();

class IgrisAppState extends ChangeNotifier {
  IgrisAppState()
      : _goals = _seedGoals(),
        _tasks = _seedTasks() {
    _timerService = IgrisTimerService(
      onChanged: (snapshot) {
        _timerSnapshot = snapshot;
        notifyListeners();
      },
      onCompleted: (snapshot) {
        _timerSnapshot = snapshot;
        if (snapshot.isPomodoro &&
            snapshot.phaseLabel.toLowerCase().contains('break')) {
          _assistantMessage =
              'Focus session complete. Break phase has started.';
        } else if (snapshot.taskTitle != null) {
          _assistantMessage = 'Timer complete for ${snapshot.taskTitle}.';
        } else {
          _assistantMessage = 'Timer complete.';
        }
        notifyListeners();
      },
    );
    _voiceHandlers = VoiceTaskHandlers(
      notificationService: _notificationService,
      timerService: _timerService,
    );
  }

  static const defaultSampleCommand = 'Add a task to study quant at 8 PM';
  static const sampleCommands = [
    'Add a task to study quant at 8 PM',
    'Change gym recovery to 7 PM',
    'Mark quant revision as done',
    'Move all tasks to tomorrow',
    'I studied for 1 hour',
    'Start pomodoro for founder deep work',
    'Set reminder to review goals at 9 PM',
  ];

  final Random _random = Random();
  final SpeechService _speechService = MockSpeechService();
  final VoiceIntentParser _intentParser = const VoiceIntentParser();
  final AssistantNotificationService _notificationService =
      AssistantNotificationService();
  final ApiService _apiService = ApiService();
  List<IgrisGoal> _goals;
  List<IgrisTask> _tasks;
  List<api.Task> _remoteTasks = const [];
  late final IgrisTimerService _timerService;
  late final VoiceTaskHandlers _voiceHandlers;

  StreamSubscription<String>? _speechSubscription;
  int _selectedTabIndex = 0;
  bool _isListening = false;
  bool _isProcessingVoice = false;
  bool _isLoadingRemoteTasks = false;
  bool _hasLoadedRemoteTasks = false;
  String _liveTranscript = '';
  String? _tasksError;
  String? _assistantMessage;
  String? _assistantFollowUp;
  VoiceIntent? _lastIntent;
  AssistantResult? _lastAssistantResult;
  TimerSnapshot _timerSnapshot = const TimerSnapshot.idle();
  List<NotificationEvent> _scheduledNotifications = const [];

  List<IgrisTask> get tasks => List.unmodifiable(_tasks);
  List<api.Task> get remoteTasks => List.unmodifiable(_remoteTasks);
  List<IgrisGoal> get goals => List.unmodifiable(_goals);
  List<api.Task> get todayRemoteTasks => _remoteTasks
      .where(
          (task) => task.scheduledTime != null && _isToday(task.scheduledTime!))
      .toList()
    ..sort(_compareRemoteTasks);
  List<api.Task> get queueRemoteTasks => _remoteTasks
      .where((task) =>
          task.scheduledTime == null ||
          !_isToday(task.scheduledTime!) ||
          task.isSkipped)
      .toList()
    ..sort(_compareRemoteTasks);
  List<api.Task> get drawerRemoteTasks => queueRemoteTasks;
  List<IgrisTask> get todayTasks =>
      _tasks.where((task) => task.scheduledForToday).toList()
        ..sort((left, right) => left.startLabel.compareTo(right.startLabel));
  List<IgrisTask> get poolTasks => _tasks
      .where((task) =>
          !task.scheduledForToday || task.status == IgrisTaskStatus.skipped)
      .toList();
  int get selectedTabIndex => _selectedTabIndex;
  bool get isListening => _isListening;
  bool get isProcessingVoice => _isProcessingVoice;
  bool get isLoadingRemoteTasks => _isLoadingRemoteTasks;
  bool get hasLoadedRemoteTasks => _hasLoadedRemoteTasks;
  String get liveTranscript => _liveTranscript;
  String? get tasksError => _tasksError;
  String? get assistantMessage => _assistantMessage;
  String? get assistantFollowUp => _assistantFollowUp;
  VoiceIntent? get lastIntent => _lastIntent;
  AssistantResult? get lastAssistantResult => _lastAssistantResult;
  TimerSnapshot get timerSnapshot => _timerSnapshot;
  List<NotificationEvent> get scheduledNotifications =>
      List.unmodifiable(_scheduledNotifications);

  int get remainingTasks => todayTasks
      .where((task) => task.status != IgrisTaskStatus.completed)
      .length;

  int get completionPercent => todayTasks.isEmpty
      ? 0
      : ((todayTasks
                      .where((task) => task.status == IgrisTaskStatus.completed)
                      .length /
                  todayTasks.length) *
              100)
          .round();

  int get productiveMinutes => _tasks
      .where((task) =>
          task.status == IgrisTaskStatus.completed ||
          task.status == IgrisTaskStatus.active)
      .fold(0, (sum, task) => sum + task.actualTimeSpent);

  int get goalsAchieved =>
      _tasks.where((task) => task.status == IgrisTaskStatus.completed).length ~/
      2;

  int get remainingRemoteTasks =>
      todayRemoteTasks.where((task) => task.status != 'completed').length;

  @override
  void dispose() {
    _speechSubscription?.cancel();
    _timerService.dispose();
    super.dispose();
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
      ]);
      _remoteTasks = results[0] as List<api.Task>;
      _goals = results[1] as List<IgrisGoal>;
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

  Future<void> completeRemoteTask(String id) async {
    try {
      await _apiService.completeTask(id);
      await refreshRemoteTasks();
    } catch (error) {
      _tasksError = error.toString();
      debugPrint('completeRemoteTask error: $error');
      notifyListeners();
    }
  }

  Future<void> skipRemoteTask(String id) async {
    try {
      await _apiService.skipTask(id);
      await refreshRemoteTasks();
    } catch (error) {
      _tasksError = error.toString();
      debugPrint('skipRemoteTask error: $error');
      notifyListeners();
    }
  }

  Future<void> toggleRemoteNotification(String id) async {
    final index = _remoteTasks.indexWhere((task) => task.id == id);
    if (index == -1) {
      return;
    }

    final original = _remoteTasks[index];
    _remoteTasks = [..._remoteTasks]..[index] = original.copyWith(
        notificationEnabled: !original.notificationEnabled,
      );
    notifyListeners();

    try {
      await _apiService.toggleNotification(id);
    } catch (error) {
      _remoteTasks = [..._remoteTasks]..[index] = original;
      _tasksError = error.toString();
      debugPrint('toggleRemoteNotification error: $error');
      notifyListeners();
    }
  }

  Future<void> toggleRemoteAlarm(String id) async {
    final index = _remoteTasks.indexWhere((task) => task.id == id);
    if (index == -1) {
      return;
    }

    final original = _remoteTasks[index];
    _remoteTasks = [..._remoteTasks]..[index] =
        original.copyWith(alarmEnabled: !original.alarmEnabled);
    notifyListeners();

    try {
      await _apiService.toggleAlarm(id);
    } catch (error) {
      _remoteTasks = [..._remoteTasks]..[index] = original;
      _tasksError = error.toString();
      debugPrint('toggleRemoteAlarm error: $error');
      notifyListeners();
    }
  }

  Future<void> createRemoteTask({
    required String title,
    required int duration,
    required int priority,
    required String goalId,
    DateTime? scheduledTime,
  }) async {
    try {
      final created = await _apiService.createTask(
        title: title,
        duration: duration,
        priority: priority,
        goalId: goalId,
        scheduledTime: scheduledTime,
      );
      _remoteTasks = [..._remoteTasks, created]..sort(_compareRemoteTasks);
      _hasLoadedRemoteTasks = true;
      _tasksError = null;
      notifyListeners();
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
    Object? scheduledTime = _scheduledTimeUnchanged,
  }) async {
    try {
      final updated = await _apiService.updateTask(
        id: id,
        title: title,
        duration: duration,
        priority: priority,
        goalId: goalId,
        status: status,
        scheduledTime: scheduledTime,
      );
      _replaceRemoteTask(updated);
      _tasksError = null;
      notifyListeners();
    } catch (error) {
      _tasksError = error.toString();
      debugPrint('updateRemoteTask error: $error');
      notifyListeners();
      rethrow;
    }
  }

  Future<void> deleteRemoteTask(String id) async {
    final original = _remoteTasks;
    _remoteTasks = _remoteTasks.where((task) => task.id != id).toList();
    notifyListeners();

    try {
      await _apiService.deleteTask(id);
      _tasksError = null;
    } catch (error) {
      _remoteTasks = original;
      _tasksError = error.toString();
      debugPrint('deleteRemoteTask error: $error');
      notifyListeners();
      rethrow;
    }
  }

  Future<void> assignRemoteTaskToToday(String id,
      {DateTime? scheduledTime}) async {
    final original = [..._remoteTasks];
    final task = _remoteTasks.firstWhere((item) => item.id == id);
    final optimistic = task.copyWith(
      scheduledTime: scheduledTime ?? _nextAvailableSlot(),
      status: 'pending',
    );
    _replaceRemoteTask(optimistic);
    notifyListeners();

    try {
      await _apiService.updateTask(
        id: id,
        scheduledTime: optimistic.scheduledTime,
        status: 'pending',
      );
      await _rescheduleTodayTimeline();
    } catch (error) {
      _remoteTasks = original;
      _tasksError = error.toString();
      debugPrint('assignRemoteTaskToToday error: $error');
      notifyListeners();
      rethrow;
    }
  }

  Future<void> moveRemoteTaskToQueue(String id) async {
    final original = [..._remoteTasks];
    final task = _remoteTasks.firstWhere((item) => item.id == id);
    _replaceRemoteTask(task.copyWith(scheduledTime: null, status: 'pending'));
    notifyListeners();

    try {
      await _apiService.updateTask(
        id: id,
        scheduledTime: null,
        status: 'pending',
      );
      await _rescheduleTodayTimeline();
    } catch (error) {
      _remoteTasks = original;
      _tasksError = error.toString();
      debugPrint('moveRemoteTaskToQueue error: $error');
      notifyListeners();
      rethrow;
    }
  }

  Future<void> createRemoteGoal({
    required String name,
    required int priority,
  }) async {
    final created =
        await _apiService.createGoal(name: name, priority: priority);
    _goals = [..._goals, created]
      ..sort((left, right) => right.priority.compareTo(left.priority));
    notifyListeners();
  }

  void syncRemoteSnapshot({
    required List<api.Task> tasks,
    required List<IgrisGoal> goals,
  }) {
    _remoteTasks = [...tasks]..sort(_compareRemoteTasks);
    _goals = [...goals]
      ..sort((left, right) => right.priority.compareTo(left.priority));
    _hasLoadedRemoteTasks = true;
    _tasksError = null;
    notifyListeners();
  }

  api.Task? get currentRemoteTask {
    final today = todayRemoteTasks;
    if (today.isEmpty) return null;

    for (final task in today) {
      if (task.status == 'pending') {
        return task;
      }
    }
    return today.first;
  }

  String remoteGoalNameFor(String goalId) {
    for (final goal in _goals) {
      if (goal.id == goalId) {
        return goal.name;
      }
    }
    return 'Goal';
  }

  void _replaceRemoteTask(api.Task updatedTask) {
    _remoteTasks = _remoteTasks
        .map((task) => task.id == updatedTask.id ? updatedTask : task)
        .toList()
      ..sort(_compareRemoteTasks);
  }

  void selectTab(int index) {
    _selectedTabIndex = index;
    notifyListeners();
  }

  void completeTask(String id) {
    _replaceTask(
      id,
      (task) => task.copyWith(
        status: IgrisTaskStatus.completed,
        actualTimeSpent: task.minutes,
        scheduledForToday: true,
      ),
    );
  }

  void skipTask(String id) {
    _replaceTask(
      id,
      (task) => task.copyWith(
        status: IgrisTaskStatus.skipped,
        actualTimeSpent: 0,
        scheduledForToday: false,
        startLabel: '--:--',
        endLabel: '--:--',
      ),
    );
  }

  void cycleTaskState(String id) {
    _replaceTask(
      id,
      (task) {
        switch (task.status) {
          case IgrisTaskStatus.pending:
            return task.copyWith(
              status: IgrisTaskStatus.active,
              actualTimeSpent: task.minutes ~/ 2,
              scheduledForToday: true,
            );
          case IgrisTaskStatus.active:
            return task.copyWith(
              status: IgrisTaskStatus.completed,
              actualTimeSpent: task.minutes,
              scheduledForToday: true,
            );
          case IgrisTaskStatus.completed:
            return task.copyWith(
              status: IgrisTaskStatus.pending,
              actualTimeSpent: 0,
              scheduledForToday: true,
            );
          case IgrisTaskStatus.skipped:
            return task.copyWith(
              status: IgrisTaskStatus.pending,
              scheduledForToday: false,
            );
        }
      },
    );
  }

  void assignTaskToToday(String id) {
    final slottedCount = todayTasks.length;
    final startHour = 12 + min(slottedCount, 8);
    _replaceTask(
      id,
      (task) => task.copyWith(
        scheduledForToday: true,
        status: IgrisTaskStatus.pending,
        startLabel: '${startHour.toString().padLeft(2, '0')}:00',
        endLabel: '${(startHour + 1).toString().padLeft(2, '0')}:00',
      ),
      recalculateAfter: true,
    );
  }

  Future<void> beginVoiceSession({
    String simulatedTranscript = defaultSampleCommand,
  }) async {
    await _speechSubscription?.cancel();
    _isListening = true;
    _isProcessingVoice = true;
    _liveTranscript = '';
    _assistantMessage = 'Listening for your command.';
    _assistantFollowUp = null;
    notifyListeners();

    _speechSubscription =
        _speechService.listen(simulatedTranscript: simulatedTranscript).listen(
      (value) {
        _liveTranscript = value;
        notifyListeners();
      },
      onDone: () {
        _isProcessingVoice = false;
        notifyListeners();
      },
    );
  }

  void startListeningSimulation() {
    _isListening = true;
    _assistantMessage = 'Listening for your command.';
    _assistantFollowUp = null;
    _liveTranscript = '';
    notifyListeners();
  }

  Future<void> simulateTranscript(String seedText) async {
    await beginVoiceSession(simulatedTranscript: seedText);
  }

  void stopListeningSimulation() {
    _speechSubscription?.cancel();
    _isListening = false;
    _isProcessingVoice = false;
    notifyListeners();
  }

  Future<void> executeVoiceTranscript([String? rawCommand]) async {
    final command = (rawCommand ?? _liveTranscript).trim();
    if (command.isEmpty) {
      _assistantMessage = 'I did not catch that command.';
      _assistantFollowUp = 'Try saying the task or timer action again.';
      notifyListeners();
      return;
    }

    final intent = _intentParser.parse(
      command,
      tasks: _tasks,
      goals: _goals,
    );
    _lastIntent = intent;

    final result = _dispatchIntent(intent);
    _lastAssistantResult = result;
    _assistantMessage = result.message;
    _assistantFollowUp = result.followUpQuestion;
    if (result.notifications.isNotEmpty) {
      _scheduledNotifications = [
        ...result.notifications,
        ..._scheduledNotifications,
      ];
    }

    _recalculateActiveTask();
    _isListening = false;
    _isProcessingVoice = false;
    notifyListeners();
  }

  void applyVoiceCommand(String command) {
    executeVoiceTranscript(command);
  }

  List<double> generateWaveformSamples() {
    return List<double>.generate(
      18,
      (index) => 0.2 + (_random.nextDouble() * (_isListening ? 1.0 : 0.45)),
    );
  }

  String goalNameFor(String goalId) {
    return _goals.firstWhere((goal) => goal.id == goalId).name;
  }

  void updateTask(
    String id, {
    required String title,
    required int minutes,
    required String goalId,
    required DateTime deadline,
    required IgrisTaskStatus status,
    required int priority,
  }) {
    _replaceTask(
      id,
      (task) {
        final nextScheduledForToday =
            status != IgrisTaskStatus.skipped ? task.scheduledForToday : false;
        final nextStartLabel =
            nextScheduledForToday ? task.startLabel : '--:--';
        final nextEndLabel = nextScheduledForToday
            ? _formatEndLabel(nextStartLabel, minutes)
            : '--:--';

        final updated = task.copyWith(
          title: title,
          minutes: minutes,
          goalId: goalId,
          priority: priority,
          deadline: deadline,
          status: status,
          scheduledForToday: nextScheduledForToday,
          startLabel: nextStartLabel,
          endLabel: nextEndLabel,
          actualTimeSpent: status == IgrisTaskStatus.completed
              ? minutes
              : status == IgrisTaskStatus.active
                  ? max(task.actualTimeSpent, minutes ~/ 2)
                  : 0,
          timerDuration: task.isPomodoroEnabled ? 25 : minutes,
          details:
              '${goalNameFor(goalId)} • Priority $priority • Updated for sharper execution.',
        );
        _scheduledNotifications = [
          ..._notificationService.scheduleForTask(updated),
          ..._scheduledNotifications,
        ];
        return updated;
      },
      recalculateAfter: true,
    );
  }

  void deleteTask(String id) {
    _tasks = _tasks.where((task) => task.id != id).toList();
    _recalculateActiveTask();
    notifyListeners();
  }

  AssistantResult _dispatchIntent(VoiceIntent intent) {
    switch (intent.type) {
      case VoiceIntentType.createTask:
        return _voiceHandlers.createTaskFromVoice(
          intent: intent,
          tasks: _tasks,
          goals: _goals,
          onTaskCreated: (task) {
            _tasks = [..._tasks, task];
          },
        );
      case VoiceIntentType.editTask:
        return _voiceHandlers.editTaskFromVoice(
          intent: intent,
          tasks: _tasks,
          onTaskUpdated: _replaceTaskObject,
        );
      case VoiceIntentType.completeTask:
        return _voiceHandlers.completeTaskFromVoice(
          intent: intent,
          tasks: _tasks,
          onTaskUpdated: _replaceTaskObject,
        );
      case VoiceIntentType.reschedule:
        return _voiceHandlers.rescheduleFromVoice(
          intent: intent,
          tasks: _tasks,
          onTasksUpdated: (tasks) => _tasks = tasks,
        );
      case VoiceIntentType.updateProgress:
        return _voiceHandlers.updateProgressFromVoice(
          intent: intent,
          tasks: _tasks,
          onTaskUpdated: _replaceTaskObject,
        );
      case VoiceIntentType.timerControl:
        return _voiceHandlers.controlTimerFromVoice(
          intent: intent,
          tasks: _tasks,
        );
      case VoiceIntentType.reminder:
        return _voiceHandlers.createReminderFromVoice(intent: intent);
      case VoiceIntentType.unknown:
        return AssistantResult(
          success: false,
          message: 'I need a clearer command before I act.',
          followUpQuestion: intent.clarificationQuestion,
          intent: intent,
        );
    }
  }

  void _replaceTaskObject(IgrisTask updatedTask) {
    _tasks = _tasks.map((task) {
      if (task.id != updatedTask.id) {
        return task;
      }
      return updatedTask;
    }).toList();
  }

  void _replaceTask(
    String id,
    IgrisTask Function(IgrisTask task) updater, {
    bool recalculateAfter = true,
  }) {
    _tasks = _tasks.map((task) {
      if (task.id != id) {
        return task;
      }
      return updater(task);
    }).toList();
    if (recalculateAfter) {
      _recalculateActiveTask();
    }
    notifyListeners();
  }

  void _recalculateActiveTask() {
    var activeAssigned = false;
    _tasks = _tasks.map((task) {
      if (!task.scheduledForToday) {
        return task;
      }
      if (task.status == IgrisTaskStatus.completed ||
          task.status == IgrisTaskStatus.skipped) {
        return task;
      }
      if (!activeAssigned) {
        activeAssigned = true;
        return task.copyWith(
          status: IgrisTaskStatus.active,
          actualTimeSpent: max(task.actualTimeSpent, task.minutes ~/ 2),
        );
      }
      return task.copyWith(status: IgrisTaskStatus.pending, actualTimeSpent: 0);
    }).toList();
  }

  static List<IgrisGoal> _seedGoals() {
    return const [
      IgrisGoal(id: 'g1', name: 'GMAT Prep', priority: 5, progress: 0.72),
      IgrisGoal(id: 'g2', name: 'Startup', priority: 4, progress: 0.58),
      IgrisGoal(id: 'g3', name: 'Fitness', priority: 3, progress: 0.64),
    ];
  }

  int _compareRemoteTasks(api.Task left, api.Task right) {
    final leftTime = left.scheduledTime;
    final rightTime = right.scheduledTime;
    if (leftTime == null && rightTime == null) {
      return right.priority.compareTo(left.priority);
    }
    if (leftTime == null) return 1;
    if (rightTime == null) return -1;
    final byTime = leftTime.compareTo(rightTime);
    if (byTime != 0) return byTime;
    return right.priority.compareTo(left.priority);
  }

  Future<void> _rescheduleTodayTimeline() async {
    final original = [..._remoteTasks];
    final completedToday = todayRemoteTasks
        .where((task) => task.status == 'completed')
        .toList()
      ..sort(_compareRemoteTasks);
    final movableToday =
        todayRemoteTasks.where((task) => task.status != 'completed').toList()
          ..sort((left, right) {
            final byPriority = right.priority.compareTo(left.priority);
            if (byPriority != 0) return byPriority;
            return _compareRemoteTasks(left, right);
          });

    if (movableToday.isEmpty) {
      notifyListeners();
      return;
    }

    final anchor = _rescheduleAnchor(completedToday, movableToday);
    var nextSlot = anchor;
    final updatedTasks = <api.Task>[];
    for (final task in movableToday) {
      updatedTasks.add(task.copyWith(scheduledTime: nextSlot));
      nextSlot = nextSlot.add(Duration(minutes: task.duration + 10));
    }

    for (final task in updatedTasks) {
      _replaceRemoteTask(task);
    }
    notifyListeners();

    try {
      for (final task in updatedTasks) {
        final persisted = await _apiService.updateTask(
          id: task.id,
          scheduledTime: task.scheduledTime,
        );
        _replaceRemoteTask(persisted);
      }
      _tasksError = null;
      notifyListeners();
    } catch (error) {
      _remoteTasks = original;
      _tasksError = error.toString();
      debugPrint('rescheduleTodayTimeline error: $error');
      notifyListeners();
    }
  }

  DateTime _rescheduleAnchor(
    List<api.Task> completedToday,
    List<api.Task> movableToday,
  ) {
    if (completedToday.isNotEmpty) {
      final lastCompleted = completedToday.last;
      return lastCompleted.scheduledTime!.add(
        Duration(minutes: lastCompleted.duration + 10),
      );
    }

    final firstExisting = movableToday
        .map((task) => task.scheduledTime)
        .whereType<DateTime>()
        .fold<DateTime?>(null, (current, value) {
      if (current == null || value.isBefore(current)) {
        return value;
      }
      return current;
    });

    if (firstExisting != null) {
      return firstExisting;
    }

    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day, 8);
    return now.isAfter(startOfDay) ? _roundToNextHalfHour(now) : startOfDay;
  }

  DateTime _roundToNextHalfHour(DateTime value) {
    final remainder = value.minute % 30;
    final addMinutes = remainder == 0 ? 0 : 30 - remainder;
    final rounded = DateTime(
      value.year,
      value.month,
      value.day,
      value.hour,
      value.minute,
    ).add(Duration(minutes: addMinutes));
    return DateTime(
      rounded.year,
      rounded.month,
      rounded.day,
      rounded.hour,
      rounded.minute,
    );
  }

  static List<IgrisTask> _buildSeedTasks(DateTime now) {
    return [
      IgrisTask(
        id: 't1',
        title: 'Shadow Planning',
        goalId: 'g2',
        priority: 4,
        startLabel: '07:00',
        endLabel: '07:45',
        minutes: 45,
        status: IgrisTaskStatus.completed,
        actualTimeSpent: 45,
        scheduledForToday: true,
        createdAt: now.subtract(const Duration(days: 4, hours: 2)),
        isPomodoroEnabled: false,
        timerDuration: 45,
        deadline: now.add(const Duration(hours: 2)),
        details: 'Early strategic alignment before execution begins.',
      ),
      IgrisTask(
        id: 't2',
        title: 'Quant Revision',
        goalId: 'g1',
        priority: 5,
        startLabel: '09:00',
        endLabel: '10:30',
        minutes: 90,
        status: IgrisTaskStatus.active,
        actualTimeSpent: 52,
        scheduledForToday: true,
        createdAt: now.subtract(const Duration(days: 3, hours: 3)),
        isPomodoroEnabled: true,
        timerDuration: 25,
        deadline: now.add(const Duration(days: 1)),
        details: 'Focus block dedicated to high-value quant practice.',
      ),
      IgrisTask(
        id: 't3',
        title: 'Founder Deep Work',
        goalId: 'g2',
        priority: 5,
        startLabel: '11:00',
        endLabel: '12:30',
        minutes: 90,
        status: IgrisTaskStatus.pending,
        actualTimeSpent: 0,
        scheduledForToday: true,
        createdAt: now.subtract(const Duration(days: 2, hours: 1)),
        isPomodoroEnabled: true,
        timerDuration: 25,
        deadline: now.add(const Duration(days: 1)),
        details: 'Build strategy and make one irreversible product decision.',
      ),
      IgrisTask(
        id: 't4',
        title: 'System Review',
        goalId: 'g2',
        priority: 3,
        startLabel: '15:00',
        endLabel: '15:40',
        minutes: 40,
        status: IgrisTaskStatus.pending,
        actualTimeSpent: 0,
        scheduledForToday: true,
        createdAt: now.subtract(const Duration(days: 1, hours: 5)),
        isPomodoroEnabled: false,
        timerDuration: 40,
        deadline: now.add(const Duration(days: 2)),
        details: 'Audit open loops and realign the remaining day.',
      ),
      IgrisTask(
        id: 't5',
        title: 'Night Reset',
        goalId: 'g3',
        priority: 2,
        startLabel: '20:00',
        endLabel: '20:30',
        minutes: 30,
        status: IgrisTaskStatus.pending,
        actualTimeSpent: 0,
        scheduledForToday: true,
        createdAt: now.subtract(const Duration(days: 1)),
        isPomodoroEnabled: false,
        timerDuration: 30,
        deadline: now.add(const Duration(days: 2)),
        details: 'Close the day with a recovery-first routine.',
      ),
      IgrisTask(
        id: 't6',
        title: 'Gym Recovery',
        goalId: 'g3',
        priority: 3,
        startLabel: '--:--',
        endLabel: '--:--',
        minutes: 60,
        status: IgrisTaskStatus.pending,
        actualTimeSpent: 0,
        scheduledForToday: false,
        createdAt: now.subtract(const Duration(days: 5)),
        isPomodoroEnabled: false,
        timerDuration: 60,
        deadline: now.add(const Duration(days: 3)),
        details: 'Available in the Drawer for manual assignment.',
      ),
      IgrisTask(
        id: 't7',
        title: 'Inbox Cleanup',
        goalId: 'g2',
        priority: 1,
        startLabel: '--:--',
        endLabel: '--:--',
        minutes: 20,
        status: IgrisTaskStatus.skipped,
        actualTimeSpent: 0,
        scheduledForToday: false,
        createdAt: now.subtract(const Duration(days: 6)),
        isPomodoroEnabled: false,
        timerDuration: 20,
        deadline: now.add(const Duration(days: 4)),
        details: 'Low-value admin work currently deferred.',
      ),
      IgrisTask(
        id: 't8',
        title: 'Reading Sprint',
        goalId: 'g1',
        priority: 3,
        startLabel: '--:--',
        endLabel: '--:--',
        minutes: 45,
        status: IgrisTaskStatus.pending,
        actualTimeSpent: 0,
        scheduledForToday: false,
        createdAt: now.subtract(const Duration(days: 2, hours: 6)),
        isPomodoroEnabled: false,
        timerDuration: 45,
        deadline: now.add(const Duration(days: 5)),
        details: 'A future study block waiting in the Drawer.',
      ),
    ];
  }

  static List<IgrisTask> _seedTasks() {
    final now = DateTime.now();
    return _buildSeedTasks(now);
  }

  static String _formatEndLabel(String startLabel, int minutes) {
    if (startLabel == '--:--') {
      return '--:--';
    }
    try {
      final parsed = DateFormat('HH:mm').parseStrict(startLabel);
      final ended = parsed.add(Duration(minutes: minutes));
      return DateFormat('HH:mm').format(ended);
    } catch (_) {
      return startLabel;
    }
  }

  bool _isToday(DateTime value) {
    final now = DateTime.now();
    return value.year == now.year &&
        value.month == now.month &&
        value.day == now.day;
  }

  DateTime _nextAvailableSlot() {
    final now = DateTime.now();
    final today = todayRemoteTasks;
    if (today.isEmpty) {
      return DateTime(now.year, now.month, now.day, 9);
    }

    final latest = today.last.scheduledTime!.toLocal();
    return latest.add(Duration(minutes: today.last.duration + 30));
  }
}
