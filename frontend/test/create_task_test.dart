import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:igris/core/beta_identity.dart';
import 'package:igris/services/api_service.dart';
import 'package:igris/widgets/add_task_modal.dart';

void main() {
  testWidgets('create task modal supports users with no goals', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AddTaskModal(goals: []),
        ),
      ),
    );

    expect(find.text('Create task'), findsOneWidget);
    expect(find.text('No goal'), findsOneWidget);
  });

  test('create task sends a null goal when no goal is selected', () async {
    BetaIdentity.userId = 'beta-create-task-test';
    late Map<String, dynamic> requestBody;
    final client = MockClient((request) async {
      requestBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'id': '11111111-1111-4111-8111-111111111111',
          'title': 'First task',
          'duration': 30,
          'time_spent': 0,
          'priority': 3,
          'goal_id': null,
          'status': 'PENDING',
          'deadline': null,
          'created_at': '2026-06-15T00:00:00Z',
          'completed_at': null,
          'reschedule_count': 0,
          'alarm_enabled': false,
          'today_order': null,
          'queue_order': 1,
        }),
        201,
      );
    });

    await ApiService(client: client, baseUrl: 'https://example.test')
        .createTask(
      title: 'First task',
      duration: 30,
      priority: 3,
    );

    expect(requestBody['goal_id'], isNull);
  });
}
