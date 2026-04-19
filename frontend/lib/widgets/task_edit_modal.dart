import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/igris_goal.dart';
import '../models/igris_task.dart';
import '../providers/igris_app_state.dart';
import '../theme/app_theme.dart';
import 'editable_field.dart';
import 'goal_dropdown.dart';
import 'priority_selector.dart';

class TaskEditModal extends StatefulWidget {
  const TaskEditModal({
    super.key,
    required this.task,
    required this.goals,
  });

  final IgrisTask task;
  final List<IgrisGoal> goals;

  static Future<void> show(
    BuildContext context, {
    required IgrisTask task,
  }) {
    final goals = context.read<IgrisAppState>().goals;
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Task edit',
      barrierColor: Colors.black.withValues(alpha: 0.62),
      pageBuilder: (_, __, ___) => TaskEditModal(task: task, goals: goals),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved =
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 8 * curved.value,
            sigmaY: 8 * curved.value,
          ),
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.9, end: 1).animate(curved),
              child: child,
            ),
          ),
        );
      },
    );
  }

  @override
  State<TaskEditModal> createState() => _TaskEditModalState();
}

class _TaskEditModalState extends State<TaskEditModal> {
  late final TextEditingController _titleController;
  late final TextEditingController _durationController;
  late int _priority;
  late String _goalId;
  late IgrisTaskStatus _status;
  late DateTime _deadline;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.task.title);
    _durationController = TextEditingController(text: '${widget.task.minutes}');
    _priority = widget.task.priority;
    _goalId = widget.task.goalId;
    _status = widget.task.status;
    _deadline =
        widget.task.deadline ?? DateTime.now().add(const Duration(days: 1));
  }

  @override
  void dispose() {
    _titleController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final maxWidth = width > 720 ? 460.0 : width * 0.82;

    return Center(
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppTheme.panel,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                    color: AppTheme.neonPurple.withValues(alpha: 0.34)),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.neonPurple.withValues(alpha: 0.16),
                    blurRadius: 30,
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28),
                    blurRadius: 24,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Edit task',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Task ID: ${widget.task.id}',
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 18),
                    EditableField(
                      label: 'Task Title',
                      child: TextField(
                        controller: _titleController,
                        autofocus: true,
                        decoration: _inputDecoration(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    EditableField(
                      label: 'Duration',
                      child: TextField(
                        controller: _durationController,
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration(suffixText: 'min'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    EditableField(
                      label: 'Priority',
                      child: PrioritySelector(
                        value: _priority,
                        onChanged: (value) => setState(() => _priority = value),
                      ),
                    ),
                    const SizedBox(height: 14),
                    EditableField(
                      label: 'Goal',
                      child: GoalDropdown(
                        goals: widget.goals,
                        value: _goalId,
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() => _goalId = value);
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    EditableField(
                      label: 'Deadline',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: _pickDeadline,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 14),
                          decoration: _boxDecoration(),
                          child: Row(
                            children: [
                              const Icon(Icons.event_outlined,
                                  color: AppTheme.electricViolet),
                              const SizedBox(width: 10),
                              Text(DateFormat('dd MMM yyyy').format(_deadline)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    EditableField(
                      label: 'Status',
                      child: SegmentedButton<IgrisTaskStatus>(
                        style: ButtonStyle(
                          backgroundColor: WidgetStateProperty.resolveWith(
                            (states) => states.contains(WidgetState.selected)
                                ? AppTheme.neonPurple.withValues(alpha: 0.18)
                                : AppTheme.panelAlt,
                          ),
                          foregroundColor: const WidgetStatePropertyAll(
                              AppTheme.textPrimary),
                          side: const WidgetStatePropertyAll(
                              BorderSide(color: AppTheme.line)),
                        ),
                        segments: const [
                          ButtonSegment(
                              value: IgrisTaskStatus.pending,
                              label: Text('Pending')),
                          ButtonSegment(
                              value: IgrisTaskStatus.active,
                              label: Text('Active')),
                          ButtonSegment(
                              value: IgrisTaskStatus.completed,
                              label: Text('Done')),
                          ButtonSegment(
                              value: IgrisTaskStatus.skipped,
                              label: Text('Skipped')),
                        ],
                        selected: {_status},
                        onSelectionChanged: (value) =>
                            setState(() => _status = value.first),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Created ${DateFormat('dd MMM yyyy, hh:mm a').format(widget.task.createdAt)}',
                      style: const TextStyle(color: AppTheme.textMuted),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Delete task',
                          onPressed: () {
                            context
                                .read<IgrisAppState>()
                                .deleteTask(widget.task.id);
                            Navigator.of(context).pop();
                          },
                          icon: const Icon(Icons.delete_outline_rounded,
                              color: Color(0xFFE57373)),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          onPressed: _save,
                          child: const Text('Save'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickDeadline() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppTheme.electricViolet,
              surface: AppTheme.panel,
              onSurface: AppTheme.textPrimary,
            ),
            dialogTheme: const DialogThemeData(backgroundColor: AppTheme.panel),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() => _deadline = picked);
    }
  }

  void _save() {
    final trimmedTitle = _titleController.text.trim();
    final minutes =
        int.tryParse(_durationController.text.trim()) ?? widget.task.minutes;
    if (trimmedTitle.isEmpty) {
      return;
    }

    context.read<IgrisAppState>().updateTask(
          widget.task.id,
          title: trimmedTitle,
          minutes: minutes,
          goalId: _goalId,
          deadline: _deadline,
          status: _status,
          priority: _priority,
        );
    Navigator.of(context).pop();
  }
}

InputDecoration _inputDecoration({String? suffixText}) {
  return InputDecoration(
    filled: true,
    fillColor: AppTheme.panelAlt,
    suffixText: suffixText,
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

BoxDecoration _boxDecoration() {
  return BoxDecoration(
    color: AppTheme.panelAlt,
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: AppTheme.line),
  );
}
