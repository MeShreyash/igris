import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/goal_breakdown.dart';
import '../models/igris_goal.dart';
import '../providers/igris_app_state.dart';
import '../theme/app_theme.dart';

class GoalBreakdownModal extends StatefulWidget {
  const GoalBreakdownModal({
    super.key,
    required this.goal,
  });

  final IgrisGoal goal;

  static Future<void> show(BuildContext context, IgrisGoal goal) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => GoalBreakdownModal(goal: goal),
    );
  }

  @override
  State<GoalBreakdownModal> createState() => _GoalBreakdownModalState();
}

class _GoalBreakdownModalState extends State<GoalBreakdownModal> {
  final _descriptionController = TextEditingController();
  GoalBreakdown? _breakdown;
  String? _error;
  bool _isLoading = false;
  bool _isCreating = false;

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final height = MediaQuery.sizeOf(context).height * 0.9;

    return SafeArea(
      child: Container(
        height: height,
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
        decoration: BoxDecoration(
          color: AppTheme.panel,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: AppTheme.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Break down goal',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.goal.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _isLoading || _isCreating
                      ? null
                      : () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _descriptionController,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Optional context, target, or constraints',
                filled: true,
                fillColor: AppTheme.panelAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: AppTheme.line),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_error != null)
              _BreakdownNotice(
                icon: Icons.error_outline_rounded,
                message: _error!,
                color: const Color(0xFFE57373),
              ),
            if (_error != null) const SizedBox(height: 12),
            Expanded(
              child: _buildContent(context),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLoading || _isCreating ? null : _preview,
                    icon: _isLoading
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_awesome_outlined),
                    label:
                        Text(_breakdown == null ? 'Preview plan' : 'Refresh'),
                  ),
                ),
                if (_breakdown != null) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _isCreating ? null : _createTasks,
                      icon: _isCreating
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.playlist_add_rounded),
                      label: const Text('Add to Queue'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final breakdown = _breakdown;
    if (_isLoading && breakdown == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (breakdown == null) {
      return const Center(
        child: _BreakdownNotice(
          icon: Icons.account_tree_outlined,
          message:
              'Preview a practical rule-based plan before adding any tasks.',
          color: AppTheme.softBlue,
        ),
      );
    }

    return ListView(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _BreakdownChip(label: breakdown.category),
            _BreakdownChip(label: '${breakdown.horizonWeeks} week horizon'),
            _BreakdownChip(
              label: '${breakdown.suggestedTasks.length} suggested tasks',
            ),
          ],
        ),
        const SizedBox(height: 20),
        _SectionTitle(
          title: 'Objectives',
          count: breakdown.objectives.length,
        ),
        const SizedBox(height: 8),
        for (final objective in breakdown.objectives)
          _PlanRow(
            icon: Icons.flag_outlined,
            title: objective.title,
            subtitle: objective.outcome,
          ),
        const SizedBox(height: 16),
        _SectionTitle(
          title: 'Milestones',
          count: breakdown.milestones.length,
        ),
        const SizedBox(height: 8),
        for (final milestone in breakdown.milestones)
          _PlanRow(
            icon: Icons.route_outlined,
            title: milestone.title,
            subtitle: 'Target week ${milestone.targetWeek}',
          ),
        const SizedBox(height: 16),
        _SectionTitle(
          title: 'Suggested Queue tasks',
          count: breakdown.suggestedTasks.length,
        ),
        const SizedBox(height: 8),
        for (final task in breakdown.suggestedTasks)
          _PlanRow(
            icon: task.quickWin
                ? Icons.bolt_rounded
                : Icons.check_circle_outline_rounded,
            title: task.title,
            subtitle: '${task.duration} min · Priority ${task.priority}',
          ),
      ],
    );
  }

  Future<void> _preview() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final breakdown =
          await context.read<IgrisAppState>().previewGoalBreakdown(
                widget.goal.id,
                description: _descriptionController.text,
              );
      if (!mounted) return;
      setState(() => _breakdown = breakdown);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _createTasks() async {
    setState(() {
      _isCreating = true;
      _error = null;
    });
    try {
      final count =
          await context.read<IgrisAppState>().createGoalBreakdownTasks(
                widget.goal.id,
                description: _descriptionController.text,
              );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count == 0
                ? 'Suggested tasks already exist in Queue'
                : '$count suggested tasks added to Queue',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$title · $count',
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
    );
  }
}

class _PlanRow extends StatelessWidget {
  const _PlanRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.panelAlt,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppTheme.electricViolet, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BreakdownChip extends StatelessWidget {
  const _BreakdownChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.neonPurple.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.neonPurple.withValues(alpha: 0.28)),
      ),
      child: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }
}

class _BreakdownNotice extends StatelessWidget {
  const _BreakdownNotice({
    required this.icon,
    required this.message,
    required this.color,
  });

  final IconData icon;
  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}
