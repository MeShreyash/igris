import 'package:flutter/material.dart';

import '../models/igris_goal.dart';
import '../theme/app_theme.dart';

class GoalDropdown extends StatelessWidget {
  const GoalDropdown({
    super.key,
    required this.goals,
    required this.value,
    required this.onChanged,
  });

  final List<IgrisGoal> goals;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      dropdownColor: AppTheme.panelAlt,
      decoration: _inputDecoration(),
      items: [
        const DropdownMenuItem<String>(
          value: null,
          child: Text('No goal'),
        ),
        ...goals.map(
          (goal) => DropdownMenuItem(
            value: goal.id,
            child: Text('${goal.name} • P${goal.priority}'),
          ),
        ),
      ],
      onChanged: onChanged,
    );
  }
}

InputDecoration _inputDecoration() {
  return InputDecoration(
    filled: true,
    fillColor: AppTheme.panelAlt,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppTheme.line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppTheme.line),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppTheme.electricViolet),
    ),
  );
}
