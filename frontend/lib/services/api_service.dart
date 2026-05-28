import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/assistant_chat.dart';
import '../models/igris_goal.dart';
import '../models/igris_mvp_stats.dart';
import '../models/task.dart';
import '../models/timeline_block.dart';

const _unset = Object();

class ApiService {
  ApiService({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? _resolveBaseUrl();

  final http.Client _client;
  final String _baseUrl;
  static const _configuredBaseUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: '');

  static String _resolveBaseUrl() {
    if (_configuredBaseUrl.isNotEmpty) {
      return _configuredBaseUrl;
    }
    if (kIsWeb) {
      return 'http://127.0.0.1:8000/api/v1';
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'http://10.0.2.2:8000/api/v1';
      default:
        return 'http://127.0.0.1:8000/api/v1';
    }
  }

  Future<List<Task>> getTasks() async {
    final response = await _client.get(Uri.parse('$_baseUrl/tasks'));
    _throwIfFailed(response, 'Failed to fetch tasks');
    final payload = jsonDecode(response.body) as List<dynamic>;
    return payload
        .map((item) => Task.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<IgrisGoal>> getGoals() async {
    final response = await _client.get(Uri.parse('$_baseUrl/goals'));
    _throwIfFailed(response, 'Failed to fetch goals');
    final payload = jsonDecode(response.body) as List<dynamic>;
    return payload
        .map((item) => IgrisGoal.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<TimelineBlock>> getTimelineToday() async {
    final response = await _client.get(Uri.parse('$_baseUrl/timeline/today'));
    _throwIfFailed(response, 'Failed to fetch today timeline');
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final blocks = payload['blocks'] as List<dynamic>? ?? const [];
    return blocks
        .map((item) => TimelineBlock.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> rebuildSchedule({int horizonDays = 3}) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/reschedule'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'horizon_days': horizonDays}),
    );
    _throwIfFailed(response, 'Failed to rebuild schedule');
  }

  Future<Task> createTask({
    required String title,
    required int duration,
    required int priority,
    required String goalId,
    DateTime? deadline,
  }) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/tasks'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'title': title,
        'duration': duration,
        'priority': priority,
        'goal_id': goalId,
        'deadline': deadline?.toIso8601String(),
      }),
    );
    _throwIfFailed(response, 'Failed to create task');
    return Task.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<Task> updateTask({
    required String id,
    String? title,
    int? duration,
    int? priority,
    String? goalId,
    String? status,
    Object? deadline = _unset,
    bool? alarmEnabled,
    Object? todayOrder = _unset,
    Object? queueOrder = _unset,
  }) async {
    final body = <String, dynamic>{};
    if (title != null) body['title'] = title;
    if (duration != null) body['duration'] = duration;
    if (priority != null) body['priority'] = priority;
    if (goalId != null) body['goal_id'] = goalId;
    if (status != null) body['status'] = status;
    if (!identical(deadline, _unset)) {
      body['deadline'] = (deadline as DateTime?)?.toIso8601String();
    }
    if (alarmEnabled != null) body['alarm_enabled'] = alarmEnabled;
    if (!identical(todayOrder, _unset)) {
      body['today_order'] = todayOrder;
    }
    if (!identical(queueOrder, _unset)) {
      body['queue_order'] = queueOrder;
    }

    final response = await _client.put(
      Uri.parse('$_baseUrl/tasks/$id'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    _throwIfFailed(response, 'Failed to update task');
    return Task.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<List<Task>> reorderTasks(List<Map<String, dynamic>> tasks) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/tasks/reorder'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'tasks': tasks}),
    );
    _throwIfFailed(response, 'Failed to reorder tasks');
    final payload = jsonDecode(response.body) as List<dynamic>;
    return payload
        .map((item) => Task.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> deleteTask(String id) async {
    final response = await _client.delete(Uri.parse('$_baseUrl/tasks/$id'));
    _throwIfFailed(response, 'Failed to delete task');
  }

  Future<void> completeTask(String id) async {
    await updateTask(id: id, status: 'COMPLETED');
  }

  Future<void> skipTask(String id, {int? queueOrder}) async {
    await updateTask(
      id: id,
      status: 'SKIPPED',
      queueOrder: queueOrder,
    );
  }

  Future<IgrisGoal> createGoal({
    required String name,
    required int priority,
  }) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/goals'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': name,
        'priority': priority,
      }),
    );
    _throwIfFailed(response, 'Failed to create goal');
    return IgrisGoal.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<IgrisMvpStats> getMvpStats() async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/stats/mvp'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(const <String, dynamic>{}),
    );
    _throwIfFailed(response, 'Failed to fetch stats');
    return IgrisMvpStats.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<void> startPomodoro(
    String id, {
    bool isBreak = false,
  }) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/tasks/$id/start'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'is_break': isBreak}),
    );
    _throwIfFailed(response, 'Failed to start pomodoro');
  }

  Future<void> stopPomodoro(
    String id, {
    DateTime? endedAt,
  }) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/tasks/$id/stop'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'ended_at': endedAt?.toIso8601String()}),
    );
    _throwIfFailed(response, 'Failed to stop pomodoro');
  }

  Future<AssistantChatResponse> sendAssistantMessage(String message) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/assistant/chat'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'message': message}),
    );
    _throwIfFailed(response, 'Failed to send assistant message');
    return AssistantChatResponse.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  void _throwIfFailed(http.Response response, String fallbackMessage) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    final body = response.body.isEmpty ? fallbackMessage : response.body;
    throw Exception('$fallbackMessage (${response.statusCode}): $body');
  }
}
