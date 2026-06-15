import 'task.dart';
import 'igris_goal.dart';

class AssistantChatResponse {
  const AssistantChatResponse({
    required this.reply,
    required this.intent,
    required this.actions,
    required this.tasks,
    required this.goals,
    required this.requiresConfirmation,
    required this.clarificationOptions,
    required this.timelineUpdated,
  });

  final String reply;
  final String intent;
  final List<AssistantAction> actions;
  final List<Task> tasks;
  final List<IgrisGoal> goals;
  final bool requiresConfirmation;
  final List<String> clarificationOptions;
  final bool timelineUpdated;

  factory AssistantChatResponse.fromJson(Map<String, dynamic> json) {
    return AssistantChatResponse(
      reply: json['message'] as String? ?? json['reply'] as String? ?? '',
      intent: json['intent'] as String? ?? 'unsupported',
      actions: (json['actions'] as List<dynamic>? ?? const [])
          .map((item) => AssistantAction.fromJson(item as Map<String, dynamic>))
          .toList(),
      tasks: (json['tasks'] as List<dynamic>? ?? const [])
          .map((item) => Task.fromJson(item as Map<String, dynamic>))
          .toList(),
      goals: (json['goals'] as List<dynamic>? ?? const [])
          .map((item) => IgrisGoal.fromJson(item as Map<String, dynamic>))
          .toList(),
      requiresConfirmation: json['requires_confirmation'] as bool? ?? false,
      clarificationOptions:
          (json['clarification_options'] as List<dynamic>? ?? const [])
              .whereType<String>()
              .toList(),
      timelineUpdated: json['updated_timeline'] != null,
    );
  }
}

class AssistantAction {
  const AssistantAction({
    required this.type,
    required this.targetId,
    required this.summary,
    required this.status,
    required this.data,
  });

  final String type;
  final String? targetId;
  final String summary;
  final String status;
  final Map<String, dynamic> data;

  factory AssistantAction.fromJson(Map<String, dynamic> json) {
    return AssistantAction(
      type: json['type'] as String,
      targetId: json['target_id'] as String?,
      summary: json['summary'] as String,
      status: json['status'] as String? ?? 'applied',
      data: json['data'] as Map<String, dynamic>? ?? const {},
    );
  }
}
