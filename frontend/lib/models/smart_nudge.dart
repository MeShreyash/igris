enum SmartNudgePlacement { today, queue, stats }

enum SmartNudgeTone { focus, planning, caution }

class SmartNudge {
  const SmartNudge({
    required this.id,
    required this.message,
    required this.tone,
    this.actionLabel,
  });

  final String id;
  final String message;
  final SmartNudgeTone tone;
  final String? actionLabel;
}
