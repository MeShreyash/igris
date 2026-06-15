import 'package:flutter/material.dart';

import '../models/igris_goal.dart';
import '../theme/app_theme.dart';

class GoalCard extends StatelessWidget {
  const GoalCard({
    super.key,
    required this.goal,
    required this.onBreakDown,
  });

  final IgrisGoal goal;
  final VoidCallback onBreakDown;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.panelAlt,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            goal.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            'Priority ${goal.priority}',
            style: const TextStyle(color: AppTheme.textMuted),
          ),
          const SizedBox(height: 14),
          LinearProgressIndicator(
            value: goal.progress,
            minHeight: 8,
            borderRadius: BorderRadius.circular(999),
            backgroundColor: AppTheme.line,
            valueColor: const AlwaysStoppedAnimation(AppTheme.electricViolet),
          ),
          const SizedBox(height: 10),
          Text(
            '${(goal.progress * 100).round()}% progress',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppTheme.softBlue,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onBreakDown,
              icon: const Icon(Icons.account_tree_outlined, size: 17),
              label: const Text('Break down'),
            ),
          ),
        ],
      ),
    );
  }
}
