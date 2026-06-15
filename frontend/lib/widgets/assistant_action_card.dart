import 'package:flutter/material.dart';

import '../models/assistant_chat.dart';
import '../theme/app_theme.dart';

class AssistantActionCard extends StatelessWidget {
  const AssistantActionCard({
    super.key,
    required this.action,
  });

  final AssistantAction action;

  @override
  Widget build(BuildContext context) {
    final presentation = _presentationFor(action.type);
    final applied = action.status == 'applied';
    final color = applied ? presentation.color : AppTheme.textMuted;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(presentation.icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  presentation.label,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  action.summary,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            applied ? Icons.check_circle_rounded : Icons.info_outline_rounded,
            color: color,
            size: 18,
          ),
        ],
      ),
    );
  }

  _ActionPresentation _presentationFor(String type) {
    return switch (type) {
      'create_task' => const _ActionPresentation(
          'Task created',
          Icons.add_task_rounded,
          AppTheme.softBlue,
        ),
      'create_goal' => const _ActionPresentation(
          'Goal created',
          Icons.flag_outlined,
          AppTheme.electricViolet,
        ),
      'breakdown_goal' => const _ActionPresentation(
          'Goal breakdown created',
          Icons.account_tree_outlined,
          AppTheme.electricViolet,
        ),
      'plan_day' || 'reschedule_today' => const _ActionPresentation(
          'Timeline updated',
          Icons.auto_fix_high_rounded,
          AppTheme.softBlue,
        ),
      'move_task_to_today' || 'move_task_to_queue' => const _ActionPresentation(
          'Task moved',
          Icons.swap_horiz_rounded,
          AppTheme.softBlue,
        ),
      'complete_task' => const _ActionPresentation(
          'Task completed',
          Icons.check_circle_outline_rounded,
          Color(0xFF68D391),
        ),
      'skip_task' => const _ActionPresentation(
          'Task skipped',
          Icons.skip_next_rounded,
          Color(0xFFF6C85F),
        ),
      'delete_task' => const _ActionPresentation(
          'Task deleted',
          Icons.delete_outline_rounded,
          Color(0xFFE57373),
        ),
      _ => const _ActionPresentation(
          'Action applied',
          Icons.bolt_rounded,
          AppTheme.softBlue,
        ),
    };
  }
}

class _ActionPresentation {
  const _ActionPresentation(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;
}
