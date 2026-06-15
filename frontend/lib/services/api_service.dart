import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/app_config.dart';
import '../core/beta_identity.dart';
import '../models/assistant_chat.dart';
import '../models/goal_breakdown.dart';
import '../models/igris_goal.dart';
import '../models/igris_mvp_stats.dart';
import '../models/task.dart';
import '../models/timeline_block.dart';
import 'beta_identity_client.dart';

const _unset = Object();
const Duration _defaultTimeout = Duration(seconds: 20);

class ApiException implements Exception {
  const ApiException({
    required this.message,
    required this.statusCode,
    this.code,
    this.rawBody,
  });

  final String message;
  final int statusCode;
  final String? code;
  final String? rawBody;

  bool get isSchedulerBusy =>
      statusCode == 409 &&
      (code == 'scheduler_busy' || message.toLowerCase().contains('scheduler'));

  @override
  String toString() {
    return message;
  }
}

class ApiService {
  ApiService({http.Client? client, String? baseUrl})
      : _client = BetaIdentityClient(client ?? http.Client()),
        _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;

  Map<String, String> get _headers => {'X-Igris-User-Id': BetaIdentity.userId};
  Map<String, String> get _jsonHeaders => {
        ..._headers,
        'Content-Type': 'application/json',
      };

  Future<List<Task>> getTasks() async {
    final response = await _client
        .get(Uri.parse('$_baseUrl/tasks'), headers: _headers)
        .timeout(_defaultTimeout);
    _throwIfFailed(response, 'Failed to fetch tasks');
    final payload = jsonDecode(response.body) as List<dynamic>;
    return payload
        .map((item) => Task.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<IgrisGoal>> getGoals() async {
    final response = await _client
        .get(Uri.parse('$_baseUrl/goals'), headers: _headers)
        .timeout(_defaultTimeout);
    _throwIfFailed(response, 'Failed to fetch goals');
    final payload = jsonDecode(response.body) as List<dynamic>;
    return payload
        .map((item) => IgrisGoal.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<TimelineBlock>> getTimelineToday() async {
    final response = await _client
        .get(Uri.parse('$_baseUrl/timeline/today'), headers: _headers)
        .timeout(_defaultTimeout);
    _throwIfFailed(response, 'Failed to fetch today timeline');
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final blocks = payload['blocks'] as List<dynamic>? ?? const [];
    return blocks
        .map((item) => TimelineBlock.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<TimelineBlock>> rebuildSchedule({int horizonDays = 3}) async {
    final response = await _client
        .post(
          Uri.parse('$_baseUrl/reschedule'),
          headers: _jsonHeaders,
          body: jsonEncode({'horizon_days': horizonDays}),
        )
        .timeout(_defaultTimeout);
    _throwIfFailed(response, 'Failed to rebuild schedule');
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final schedules = payload['schedules'] as List<dynamic>? ?? const [];
    if (schedules.isEmpty) {
      return getTimelineToday();
    }
    final firstSchedule = schedules.first as Map<String, dynamic>;
    final blocks = firstSchedule['blocks'] as List<dynamic>? ?? const [];
    if (blocks.isEmpty) {
      return getTimelineToday();
    }
    return blocks
        .map((item) => TimelineBlock.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Task> createTask({
    required String title,
    required int duration,
    required int priority,
    String? goalId,
    DateTime? deadline,
  }) async {
    final response = await _client
        .post(
          Uri.parse('$_baseUrl/tasks'),
          headers: _jsonHeaders,
          body: jsonEncode({
            'title': title,
            'duration': duration,
            'priority': priority,
            'goal_id': _nullIfBlank(goalId),
            'deadline': deadline?.toIso8601String(),
          }),
        )
        .timeout(_defaultTimeout);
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

    final response = await _client
        .put(
          Uri.parse('$_baseUrl/tasks/$id'),
          headers: _jsonHeaders,
          body: jsonEncode(body),
        )
        .timeout(_defaultTimeout);
    _throwIfFailed(response, 'Failed to update task');
    return Task.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<List<Task>> reorderTasks(List<Map<String, dynamic>> tasks) async {
    final response = await _client
        .post(
          Uri.parse('$_baseUrl/tasks/reorder'),
          headers: _jsonHeaders,
          body: jsonEncode({'tasks': tasks}),
        )
        .timeout(_defaultTimeout);
    _throwIfFailed(response, 'Failed to reorder tasks');
    final payload = jsonDecode(response.body) as List<dynamic>;
    return payload
        .map((item) => Task.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> deleteTask(String id) async {
    final response = await _client
        .delete(Uri.parse('$_baseUrl/tasks/$id'), headers: _headers)
        .timeout(_defaultTimeout);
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
    final response = await _client
        .post(
          Uri.parse('$_baseUrl/goals'),
          headers: _jsonHeaders,
          body: jsonEncode({
            'name': name,
            'priority': priority,
          }),
        )
        .timeout(_defaultTimeout);
    _throwIfFailed(response, 'Failed to create goal');
    return IgrisGoal.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<GoalBreakdown> previewGoalBreakdown({
    required String goalId,
    String? description,
  }) async {
    final response = await _client
        .post(
          Uri.parse('$_baseUrl/goals/$goalId/breakdown'),
          headers: _jsonHeaders,
          body: jsonEncode({
            'description': _nullIfBlank(description),
            'metadata': const <String, dynamic>{},
          }),
        )
        .timeout(_defaultTimeout);
    _throwIfFailed(response, 'Failed to break down goal');
    return GoalBreakdown.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<List<Task>> materializeGoalBreakdown({
    required String goalId,
    String? description,
  }) async {
    final response = await _client
        .post(
          Uri.parse('$_baseUrl/goals/$goalId/breakdown/materialize'),
          headers: _jsonHeaders,
          body: jsonEncode({
            'description': _nullIfBlank(description),
            'metadata': const <String, dynamic>{},
          }),
        )
        .timeout(_defaultTimeout);
    _throwIfFailed(response, 'Failed to create suggested tasks');
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    return (payload['created_tasks'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(Task.fromJson)
        .toList();
  }

  Future<IgrisMvpStats> getMvpStats() async {
    final response = await _client
        .post(
          Uri.parse('$_baseUrl/stats/mvp'),
          headers: _jsonHeaders,
          body: jsonEncode(const <String, dynamic>{}),
        )
        .timeout(_defaultTimeout);
    _throwIfFailed(response, 'Failed to fetch stats');
    return IgrisMvpStats.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<void> startPomodoro(
    String id, {
    bool isBreak = false,
  }) async {
    final response = await _client
        .post(
          Uri.parse('$_baseUrl/tasks/$id/start'),
          headers: _jsonHeaders,
          body: jsonEncode({'is_break': isBreak}),
        )
        .timeout(_defaultTimeout);
    _throwIfFailed(response, 'Failed to start pomodoro');
  }

  Future<void> stopPomodoro(
    String id, {
    DateTime? endedAt,
  }) async {
    final response = await _client
        .post(
          Uri.parse('$_baseUrl/tasks/$id/stop'),
          headers: _jsonHeaders,
          body: jsonEncode({'ended_at': endedAt?.toIso8601String()}),
        )
        .timeout(_defaultTimeout);
    _throwIfFailed(response, 'Failed to stop pomodoro');
  }

  Future<AssistantChatResponse> sendAssistantMessage(String message) async {
    final response = await _client
        .post(
          Uri.parse('$_baseUrl/assistant/chat'),
          headers: _jsonHeaders,
          body: jsonEncode({'message': message}),
        )
        .timeout(_defaultTimeout);
    _throwIfFailed(response, 'Failed to send assistant message');
    return AssistantChatResponse.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  void _throwIfFailed(http.Response response, String fallbackMessage) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    String? code;
    String message = fallbackMessage;
    if (response.body.isNotEmpty) {
      try {
        final payload = jsonDecode(response.body);
        if (payload is Map<String, dynamic>) {
          final error = payload['error'];
          if (error is Map<String, dynamic>) {
            code = error['code'] as String?;
            final apiMessage = error['message'] as String?;
            if (apiMessage != null && apiMessage.isNotEmpty) {
              message = apiMessage;
            }
          } else {
            final detail = payload['detail'];
            if (detail is String && detail.isNotEmpty) {
              message = detail;
            }
          }
        }
      } catch (_) {
        message = '$fallbackMessage (${response.statusCode})';
      }
    }
    throw ApiException(
      message: message,
      statusCode: response.statusCode,
      code: code,
      rawBody: response.body.isEmpty ? null : response.body,
    );
  }

  static String? _nullIfBlank(String? value) {
    final normalized = value?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }
}
