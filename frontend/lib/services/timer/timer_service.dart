import 'dart:async';

import '../../models/timer_snapshot.dart';

const _defaultPomodoroWorkMinutes = 25;
const _defaultPomodoroBreakMinutes = 5;

class IgrisTimerService {
  IgrisTimerService({
    required this.onChanged,
    required this.onCompleted,
  });

  final void Function(TimerSnapshot snapshot) onChanged;
  final void Function(TimerSnapshot snapshot) onCompleted;

  Timer? _ticker;
  TimerSnapshot _snapshot = const TimerSnapshot.idle();
  int _breakMinutes = _defaultPomodoroBreakMinutes;
  int _workMinutes = _defaultPomodoroWorkMinutes;

  TimerSnapshot get snapshot => _snapshot;

  TimerSnapshot start({
    required int durationMinutes,
    String? taskId,
    String? taskTitle,
    bool isPomodoro = false,
    int pomodoroWorkMinutes = 25,
    int pomodoroBreakMinutes = 5,
  }) {
    _ticker?.cancel();
    _breakMinutes = pomodoroBreakMinutes;
    _workMinutes = pomodoroWorkMinutes;

    final totalSeconds = durationMinutes * 60;
    _snapshot = TimerSnapshot(
      isRunning: true,
      isPaused: false,
      isPomodoro: isPomodoro,
      isBreak: false,
      remainingSeconds: totalSeconds,
      totalSeconds: totalSeconds,
      phaseLabel: isPomodoro ? 'Pomodoro focus' : 'Timer running',
      startedAt: DateTime.now().toUtc(),
      taskId: taskId,
      taskTitle: taskTitle,
    );
    onChanged(_snapshot);
    _startTicker();
    return _snapshot;
  }

  TimerSnapshot pause() {
    if (!_snapshot.isRunning) {
      return _snapshot;
    }
    _ticker?.cancel();
    _snapshot = _snapshot.copyWith(
      isRunning: false,
      isPaused: true,
      phaseLabel: _snapshot.isPomodoro ? 'Pomodoro paused' : 'Timer paused',
    );
    onChanged(_snapshot);
    return _snapshot;
  }

  TimerSnapshot resume() {
    if (!_snapshot.isPaused) {
      return _snapshot;
    }
    _snapshot = _snapshot.copyWith(
      isRunning: true,
      isPaused: false,
      phaseLabel: _snapshot.isPomodoro
          ? (_snapshot.isBreak ? 'Pomodoro break' : 'Pomodoro focus')
          : 'Timer running',
    );
    onChanged(_snapshot);
    _startTicker();
    return _snapshot;
  }

  TimerSnapshot stop() {
    _ticker?.cancel();
    _snapshot = const TimerSnapshot.idle();
    onChanged(_snapshot);
    return _snapshot;
  }

  void dispose() {
    _ticker?.cancel();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_snapshot.remainingSeconds <= 1) {
        if (_snapshot.isPomodoro &&
            _snapshot.phaseLabel.toLowerCase().contains('focus')) {
          final nextCount = _snapshot.completedPomodoros + 1;
          _snapshot = TimerSnapshot(
            isRunning: true,
            isPaused: false,
            isPomodoro: true,
            isBreak: true,
            remainingSeconds: _breakMinutes * 60,
            totalSeconds: _breakMinutes * 60,
            phaseLabel: 'Pomodoro break',
            startedAt: DateTime.now().toUtc(),
            taskId: _snapshot.taskId,
            taskTitle: _snapshot.taskTitle,
            completedPomodoros: nextCount,
          );
          onCompleted(_snapshot);
          onChanged(_snapshot);
          return;
        }

        final completed = _snapshot;
        stop();
        onCompleted(completed);
        return;
      }

      _snapshot = _snapshot.copyWith(
        remainingSeconds: _snapshot.remainingSeconds - 1,
      );
      onChanged(_snapshot);
    });
  }

  TimerSnapshot restartFocus({
    String? taskId,
    String? taskTitle,
  }) {
    return start(
      durationMinutes: _workMinutes,
      taskId: taskId ?? _snapshot.taskId,
      taskTitle: taskTitle ?? _snapshot.taskTitle,
      isPomodoro: true,
      pomodoroWorkMinutes: _workMinutes,
      pomodoroBreakMinutes: _breakMinutes,
    );
  }
}
