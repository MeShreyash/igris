import 'assistant_intent.dart';
import 'notification_event.dart';
import 'timer_snapshot.dart';

class AssistantResult {
  const AssistantResult({
    required this.success,
    required this.message,
    required this.intent,
    this.followUpQuestion,
    this.notifications = const [],
    this.timerSnapshot,
  });

  final bool success;
  final String message;
  final VoiceIntent intent;
  final String? followUpQuestion;
  final List<NotificationEvent> notifications;
  final TimerSnapshot? timerSnapshot;

  bool get needsFollowUp => followUpQuestion != null;
}
