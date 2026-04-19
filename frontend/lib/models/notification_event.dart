class NotificationEvent {
  const NotificationEvent({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledFor,
    required this.isAlarm,
  });

  final String id;
  final String title;
  final String body;
  final DateTime scheduledFor;
  final bool isAlarm;
}
