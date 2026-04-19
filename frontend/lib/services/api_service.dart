import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/assistant_chat.dart';
import '../models/igris_goal.dart';
import '../models/igris_mvp_stats.dart';
import '../models/task.dart';

const _apiUnset = Object();

class ApiService {
  ApiService({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? _resolveBaseUrl();

  final http.Client _client;
  final String _baseUrl;

  static String _resolveBaseUrl() {
    if (kIsWeb) {
      return 'http://127.0.0.1:8000';
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'http://10.0.2.2:8000';
      default:
        return 'http://127.0.0.1:8000';
    }
  }

  Future<List<Task>> getTasks() async {
    final uri = Uri.parse('$_baseUrl/tasks');
    debugPrint('GET $uri');
    final response = await _client.get(uri);
    debugPrint('RESPONSE ${response.statusCode}: ${response.body}');
    _throwIfFailed(response, 'Failed to fetch tasks');

    final payload = jsonDecode(response.body) as List<dynamic>;
    return payload
        .map((item) => Task.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<IgrisGoal>> getGoals() async {
    final uri = Uri.parse('$_baseUrl/goals');
    debugPrint('GET $uri');
    final response = await _client.get(uri);
    debugPrint('RESPONSE ${response.statusCode}: ${response.body}');
    _throwIfFailed(response, 'Failed to fetch goals');

    final payload = jsonDecode(response.body) as List<dynamic>;
    return payload
        .map((item) => IgrisGoal.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Task> createTask({
    required String title,
    required int duration,
    required int priority,
    required String goalId,
    DateTime? scheduledTime,
    int actualTimeSpent = 0,
    String status = 'pending',
    bool notificationEnabled = true,
    bool alarmEnabled = false,
  }) async {
    final uri = Uri.parse('$_baseUrl/tasks');
    final body = {
      'title': title,
      'duration': duration,
      'actual_time_spent': actualTimeSpent,
      'priority': priority,
      'goal_id': goalId,
      'status': status,
      'scheduled_time': scheduledTime?.toIso8601String(),
      'notification_enabled': notificationEnabled,
      'alarm_enabled': alarmEnabled,
    };
    debugPrint('POST $uri');
    debugPrint('BODY ${jsonEncode(body)}');
    final response = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    debugPrint('RESPONSE ${response.statusCode}: ${response.body}');
    _throwIfFailed(response, 'Failed to create task');
    return Task.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<Task> updateTask({
    required String id,
    String? title,
    int? duration,
    int? actualTimeSpent,
    int? priority,
    String? goalId,
    String? status,
    Object? scheduledTime = _apiUnset,
    bool? notificationEnabled,
    bool? alarmEnabled,
  }) async {
    final uri = Uri.parse('$_baseUrl/tasks/$id');
    final body = <String, dynamic>{};
    if (title != null) body['title'] = title;
    if (duration != null) body['duration'] = duration;
    if (actualTimeSpent != null) body['actual_time_spent'] = actualTimeSpent;
    if (priority != null) body['priority'] = priority;
    if (goalId != null) body['goal_id'] = goalId;
    if (status != null) body['status'] = status;
    if (!identical(scheduledTime, _apiUnset)) {
      body['scheduled_time'] = (scheduledTime as DateTime?)?.toIso8601String();
    }
    if (notificationEnabled != null) {
      body['notification_enabled'] = notificationEnabled;
    }
    if (alarmEnabled != null) body['alarm_enabled'] = alarmEnabled;

    debugPrint('PUT $uri');
    debugPrint('BODY ${jsonEncode(body)}');
    final response = await _client.put(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    debugPrint('RESPONSE ${response.statusCode}: ${response.body}');
    _throwIfFailed(response, 'Failed to update task');
    return Task.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<void> deleteTask(String id) async {
    final uri = Uri.parse('$_baseUrl/tasks/$id');
    debugPrint('DELETE $uri');
    final response = await _client.delete(uri);
    debugPrint('RESPONSE ${response.statusCode}: ${response.body}');
    _throwIfFailed(response, 'Failed to delete task');
  }

  Future<void> completeTask(String id) async {
    await _patchWithoutBody('/tasks/$id/complete', 'Failed to complete task');
  }

  Future<void> skipTask(String id) async {
    await _patchWithoutBody('/tasks/$id/skip', 'Failed to skip task');
  }

  Future<void> toggleNotification(String id) async {
    await _patchWithoutBody(
      '/tasks/$id/toggle-notification',
      'Failed to toggle notification',
    );
  }

  Future<void> toggleAlarm(String id) async {
    await _patchWithoutBody(
        '/tasks/$id/toggle-alarm', 'Failed to toggle alarm');
  }

  Future<IgrisGoal> createGoal({
    required String name,
    required int priority,
  }) async {
    final uri = Uri.parse('$_baseUrl/goals');
    final body = {
      'name': name,
      'priority': priority,
    };
    debugPrint('POST $uri');
    debugPrint('BODY ${jsonEncode(body)}');
    final response = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    debugPrint('RESPONSE ${response.statusCode}: ${response.body}');
    _throwIfFailed(response, 'Failed to create goal');
    return IgrisGoal.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<IgrisMvpStats> getMvpStats() async {
    final uri = Uri.parse('$_baseUrl/stats/mvp');
    debugPrint('POST $uri');
    final response = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(const <String, dynamic>{}),
    );
    debugPrint('RESPONSE ${response.statusCode}: ${response.body}');
    _throwIfFailed(response, 'Failed to fetch stats');
    return IgrisMvpStats.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<AssistantChatResponse> sendAssistantMessage(String message) async {
    final uri = Uri.parse('$_baseUrl/assistant/chat');
    final body = {'message': message};
    debugPrint('POST $uri');
    debugPrint('BODY ${jsonEncode(body)}');
    final response = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    debugPrint('RESPONSE ${response.statusCode}: ${response.body}');
    _throwIfFailed(response, 'Failed to send assistant message');
    return AssistantChatResponse.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<void> _patchWithoutBody(String path, String message) async {
    final uri = Uri.parse('$_baseUrl$path');
    debugPrint('PATCH $uri');
    final response = await _client.patch(uri);
    debugPrint('RESPONSE ${response.statusCode}: ${response.body}');
    _throwIfFailed(response, message);
  }

  void _throwIfFailed(http.Response response, String fallbackMessage) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    final body = response.body.isEmpty ? fallbackMessage : response.body;
    throw Exception('$fallbackMessage (${response.statusCode}): $body');
  }
}
