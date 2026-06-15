import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/igris_goal.dart';
import '../models/task.dart';
import '../providers/igris_app_state.dart';
import '../theme/app_theme.dart';
import 'editable_field.dart';
import 'goal_dropdown.dart';
import 'priority_selector.dart';

class AddTaskModal extends StatefulWidget {
  const AddTaskModal({
    super.key,
    required this.goals,
    this.task,
  });

  final List<IgrisGoal> goals;
  final Task? task;

  static Future<void> show(
    BuildContext context, {
    Task? task,
  }) {
    final goals = context.read<IgrisAppState>().goals;
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: task == null ? 'Add task' : 'Edit task',
      barrierColor: Colors.black.withValues(alpha: 0.62),
      pageBuilder: (_, __, ___) => AddTaskModal(task: task, goals: goals),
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
  State<AddTaskModal> createState() => _AddTaskModalState();
}

class _AddTaskModalState extends State<AddTaskModal> {
  late final TextEditingController _titleController;
  late final TextEditingController _durationController;
  late int _priority;
  String? _goalId;
  DateTime? _deadline;
  bool _isSaving = false;
  String? _validationMessage;

  bool get _isEditing => widget.task != null;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.task?.title ?? '');
    _durationController = TextEditingController(
      text: widget.task == null ? '45' : '${widget.task!.duration}',
    );
    _priority = widget.task?.priority ?? 3;
    _goalId = widget.task?.goalId;
    _deadline = widget.task?.deadline;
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
    final maxWidth = width > 720 ? 460.0 : width * 0.86;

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
                  color: AppTheme.neonPurple.withValues(alpha: 0.34),
                ),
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
                            _isEditing ? 'Edit task' : 'Create task',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          onPressed: _isSaving
                              ? null
                              : () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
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
                            horizontal: 14,
                            vertical: 14,
                          ),
                          decoration: _boxDecoration(),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.schedule_rounded,
                                color: AppTheme.electricViolet,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _deadline == null
                                      ? 'No deadline'
                                      : DateFormat('dd MMM, hh:mm a')
                                          .format(_deadline!.toLocal()),
                                ),
                              ),
                              if (_deadline != null)
                                IconButton(
                                  onPressed: () =>
                                      setState(() => _deadline = null),
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: AppTheme.textMuted,
                                  ),
                                  tooltip: 'Clear deadline',
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    if (_validationMessage != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color:
                              const Color(0xFFE57373).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color:
                                const Color(0xFFE57373).withValues(alpha: 0.24),
                          ),
                        ),
                        child: Text(
                          _validationMessage!,
                          style: const TextStyle(color: AppTheme.textPrimary),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    Row(
                      children: [
                        if (_isEditing) ...[
                          IconButton(
                            tooltip: 'Delete task',
                            onPressed: _isSaving ? null : _delete,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: Color(0xFFE57373),
                            ),
                          ),
                          const Spacer(),
                        ] else
                          const Spacer(),
                        TextButton(
                          onPressed: _isSaving
                              ? null
                              : () => Navigator.of(context).pop(),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          onPressed: _isSaving ? null : _save,
                          child: Text(_isEditing ? 'Save' : 'Create'),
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
    final now = DateTime.now();
    final initial = _deadline ?? now;

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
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
    if (pickedDate == null) return;
    if (!mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppTheme.electricViolet,
              surface: AppTheme.panel,
              onSurface: AppTheme.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (pickedTime == null) return;

    setState(() {
      _deadline = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    });
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    final duration = int.tryParse(_durationController.text.trim()) ?? 0;
    if (title.isEmpty || duration <= 0) {
      setState(() {
        _validationMessage = title.isEmpty
            ? 'Task title is required.'
            : 'Duration must be greater than 0.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _validationMessage = null;
    });
    final state = context.read<IgrisAppState>();

    try {
      if (_isEditing) {
        await state.updateRemoteTask(
          id: widget.task!.id,
          title: title,
          duration: duration,
          priority: _priority,
          goalId: _goalId,
          deadline: _deadline,
        );
      } else {
        await state.createRemoteTask(
          title: title,
          duration: duration,
          priority: _priority,
          goalId: _goalId,
          deadline: _deadline,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save task')),
      );
      setState(() => _isSaving = false);
    }
  }

  Future<void> _delete() async {
    if (widget.task == null) return;

    setState(() => _isSaving = true);
    try {
      await context.read<IgrisAppState>().deleteRemoteTask(widget.task!.id);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not delete task')),
      );
      setState(() => _isSaving = false);
    }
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
