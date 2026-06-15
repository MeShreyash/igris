import 'package:flutter/material.dart';

import '../models/smart_nudge.dart';
import '../theme/app_theme.dart';

class SmartNudgeStack extends StatelessWidget {
  const SmartNudgeStack({
    super.key,
    required this.nudges,
    required this.onDismiss,
    required this.onAction,
  });

  final List<SmartNudge> nudges;
  final ValueChanged<SmartNudge> onDismiss;
  final ValueChanged<SmartNudge> onAction;

  @override
  Widget build(BuildContext context) {
    if (nudges.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      children: [
        for (final nudge in nudges) ...[
          _SmartNudgeBanner(
            nudge: nudge,
            onDismiss: () => onDismiss(nudge),
            onAction: nudge.actionLabel == null ? null : () => onAction(nudge),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _SmartNudgeBanner extends StatelessWidget {
  const _SmartNudgeBanner({
    required this.nudge,
    required this.onDismiss,
    required this.onAction,
  });

  final SmartNudge nudge;
  final VoidCallback onDismiss;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final presentation = _presentationFor(nudge.tone);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: presentation.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: presentation.color.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: presentation.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              presentation.icon,
              color: presentation.color,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              nudge.message,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (onAction != null)
            TextButton(
              onPressed: onAction,
              child: Text(nudge.actionLabel!),
            ),
          IconButton(
            onPressed: onDismiss,
            icon: const Icon(Icons.close_rounded, size: 18),
            color: AppTheme.textMuted,
            tooltip: 'Dismiss',
          ),
        ],
      ),
    );
  }

  _NudgePresentation _presentationFor(SmartNudgeTone tone) {
    return switch (tone) {
      SmartNudgeTone.focus => const _NudgePresentation(
          Icons.bolt_rounded,
          AppTheme.softBlue,
        ),
      SmartNudgeTone.planning => const _NudgePresentation(
          Icons.today_outlined,
          AppTheme.electricViolet,
        ),
      SmartNudgeTone.caution => const _NudgePresentation(
          Icons.monitor_heart_outlined,
          Color(0xFFF6C85F),
        ),
    };
  }
}

class _NudgePresentation {
  const _NudgePresentation(this.icon, this.color);

  final IconData icon;
  final Color color;
}
