import 'task.dart';
import 'igris_goal.dart';

class AssistantChatResponse {
  const AssistantChatResponse({
    required this.reply,
    required this.actions,
    required this.tasks,
    required this.goals,
  });

  final String reply;
  final List<AssistantAction> actions;
  final List<Task> tasks;
  final List<IgrisGoal> goals;

  factory AssistantChatResponse.fromJson(Map<String, dynamic> json) {
    return AssistantChatResponse(
      reply: json['reply'] as String,
      actions: (json['actions'] as List<dynamic>? ?? const [])
          .map((item) => AssistantAction.fromJson(item as Map<String, dynamic>))
          .toList(),
      tasks: (json['tasks'] as List<dynamic>? ?? const [])
          .map((item) => Task.fromJson(item as Map<String, dynamic>))
          .toList(),
      goals: (json['goals'] as List<dynamic>? ?? const [])
          .map((item) => IgrisGoal.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

class AssistantAction {
  const AssistantAction({
    required this.type,
    required this.targetId,
    required this.summary,
  });

  final String type;
  final String? targetId;
  final String summary;

  factory AssistantAction.fromJson(Map<String, dynamic> json) {
    return AssistantAction(
      type: json['type'] as String,
      targetId: json['target_id'] as String?,
      summary: json['summary'] as String,
    );
  }
}
