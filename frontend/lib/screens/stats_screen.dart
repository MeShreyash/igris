import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/igris_mvp_stats.dart';
import '../models/smart_nudge.dart';
import '../providers/igris_app_state.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/mvp_productivity_graph.dart';
import '../widgets/section_panel.dart';
import '../widgets/smart_nudge_banner.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  final ApiService _apiService = ApiService();
  IgrisMvpStats? _stats;
  String? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final stats = await _apiService.getMvpStats();
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = _stats;
    final appState = context.watch<IgrisAppState>();
    final nudges = appState.smartNudgesFor(SmartNudgePlacement.stats);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Stats'),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadStats,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh stats',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _StatsErrorState(message: _error!, onRetry: _loadStats)
              : stats == null
                  ? _StatsErrorState(
                      message: 'No stats returned from the backend.',
                      onRetry: _loadStats,
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final isMobile = constraints.maxWidth < 600;
                        final isTablet = constraints.maxWidth >= 600 &&
                            constraints.maxWidth < 1024;
                        final horizontalPadding = isMobile
                            ? 16.0
                            : isTablet
                                ? 24.0
                                : 32.0;

                        final mainSections = [
                          Column(
                            children: [
                              if (nudges.isNotEmpty) ...[
                                SmartNudgeStack(
                                  nudges: nudges,
                                  onDismiss: (nudge) =>
                                      appState.dismissSmartNudge(nudge.id),
                                  onAction: (nudge) =>
                                      _handleNudgeAction(appState, nudge),
                                ),
                                const SizedBox(height: 8),
                              ],
                              _HeroSection(stats: stats),
                            ],
                          ),
                          _MetricsGrid(stats: stats),
                          SectionPanel(
                            child: MvpProductivityGraph(points: stats.trend),
                          ),
                          _StrategySection(stats: stats),
                          _InsightsSection(insights: stats.insights),
                          _ProgressSection(progress: stats.progress),
                        ];

                        if (constraints.maxWidth >= 1024) {
                          return SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(
                                horizontalPadding, 20, horizontalPadding, 28),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 7,
                                  child: Column(
                                    children: [
                                      mainSections[0],
                                      const SizedBox(height: 18),
                                      mainSections[1],
                                      const SizedBox(height: 18),
                                      mainSections[2],
                                      const SizedBox(height: 18),
                                      mainSections[3],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 18),
                                Expanded(
                                  flex: 4,
                                  child: Column(
                                    children: [
                                      mainSections[4],
                                      const SizedBox(height: 18),
                                      mainSections[5],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                              horizontalPadding, 20, horizontalPadding, 28),
                          child: Column(
                            children: [
                              for (var i = 0; i < mainSections.length; i++) ...[
                                mainSections[i],
                                if (i != mainSections.length - 1)
                                  const SizedBox(height: 18),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
    );
  }

  Future<void> _handleNudgeAction(
    IgrisAppState appState,
    SmartNudge nudge,
  ) async {
    await appState.performSmartNudgeAction(nudge);
    if (!mounted) return;
    if ((nudge.id == 'overload' || nudge.id == 'skipped_tasks') &&
        Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }
}

class _StatsErrorState extends StatelessWidget {
  const _StatsErrorState({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.insights_outlined,
              color: AppTheme.textMuted,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              'Could not load stats',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.textMuted),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroSection extends StatelessWidget {
  const _HeroSection({required this.stats});

  final IgrisMvpStats stats;

  @override
  Widget build(BuildContext context) {
    return SectionPanel(
      child: Column(
        children: [
          Text(
            'Productivity Score',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppTheme.textMuted,
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 12),
          Text(
            '${stats.summary.productivityScore}',
            style: Theme.of(context).textTheme.displayMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppTheme.electricViolet,
                ),
          ),
          const SizedBox(height: 10),
          Text(
            'You are doing better than last week',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            '${stats.summary.weeklyChange} vs last week',
            style: const TextStyle(
              color: AppTheme.softBlue,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricsGrid extends StatelessWidget {
  const _MetricsGrid({required this.stats});

  final IgrisMvpStats stats;

  @override
  Widget build(BuildContext context) {
    final metrics = [
      (
        'Completed',
        '${stats.execution.tasksCompleted}/${stats.execution.tasksPlanned}'
      ),
      (
        'Plan completion',
        '${stats.execution.planCompletionRate.round()}%',
      ),
      (
        'High priority',
        '${stats.execution.highPriorityCompletionRate.round()}%',
      ),
      ('Skip rate', '${stats.execution.skipRate.round()}%'),
      ('Focus minutes', '${stats.quality.focusMinutes} min'),
      ('Goal alignment', '${stats.strategy.goalAlignmentRate.round()}%'),
      ('Overload', _formatOverloadStatus(stats.execution.overloadStatus)),
      ('Planned minutes', '${stats.execution.plannedMinutes} min'),
      ('Completed minutes', '${stats.execution.completedMinutes} min'),
      ('Streak', '${stats.execution.streak} days'),
      (
        'Stability',
        stats.execution.scheduleStability == null
            ? 'Unavailable'
            : '${stats.execution.scheduleStability}',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth < 600
            ? 2
            : constraints.maxWidth < 1024
                ? 2
                : 4;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: metrics.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: constraints.maxWidth < 600 ? 1.5 : 1.8,
          ),
          itemBuilder: (context, index) {
            final metric = metrics[index];
            return SectionPanel(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    metric.$1,
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    metric.$2,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _formatOverloadStatus(String status) {
    switch (status) {
      case 'high':
        return 'High';
      case 'medium':
        return 'Medium';
      default:
        return 'Low';
    }
  }
}

class _StrategySection extends StatelessWidget {
  const _StrategySection({required this.stats});

  final IgrisMvpStats stats;

  @override
  Widget build(BuildContext context) {
    return SectionPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Strategy',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 18),
          Text(
            'High-value work',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppTheme.textMuted,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            '${stats.strategy.highValueWorkRatio.round()}%',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 20),
          Text(
            'Goal alignment rate',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppTheme.textMuted,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            '${stats.strategy.goalAlignmentRate.round()}%',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 20),
          Text(
            'Goal alignment',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppTheme.textMuted,
                ),
          ),
          const SizedBox(height: 12),
          ...stats.strategy.goalAlignment.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(item.goalName)),
                      Text(
                        '${item.percent.round()}%',
                        style: const TextStyle(color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: item.percent / 100,
                      minHeight: 8,
                      backgroundColor: AppTheme.line,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppTheme.electricViolet,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InsightsSection extends StatelessWidget {
  const _InsightsSection({required this.insights});

  final List<String> insights;

  @override
  Widget build(BuildContext context) {
    return SectionPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Insights',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 14),
          ...insights.map(
            (insight) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.only(top: 7),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.electricViolet,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      insight,
                      style: const TextStyle(height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressSection extends StatelessWidget {
  const _ProgressSection({required this.progress});

  final MvpProgress progress;

  @override
  Widget build(BuildContext context) {
    return SectionPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Progress',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 16),
          _ProgressRow(
            label: 'Tasks completed',
            current: '${progress.thisWeekCompleted}',
            previous: '${progress.lastWeekCompleted}',
            change:
                '${progress.tasksCompletedDiff >= 0 ? '+' : ''}${progress.tasksCompletedDiff}',
          ),
          const SizedBox(height: 12),
          _ProgressRow(
            label: 'Focus time',
            current:
                '${progress.focusTimeDiff >= 0 ? '+' : ''}${progress.focusTimeDiff} min',
            previous: 'vs last week',
            change: 'focus',
          ),
          const SizedBox(height: 12),
          _ProgressRow(
            label: 'Efficiency',
            current:
                '${progress.efficiencyDiff >= 0 ? '+' : ''}${(progress.efficiencyDiff * 100).round()}%',
            previous: 'vs last week',
            change: 'efficiency',
          ),
        ],
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({
    required this.label,
    required this.current,
    required this.previous,
    required this.change,
  });

  final String label;
  final String current;
  final String previous;
  final String change;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      runSpacing: 8,
      spacing: 12,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 150,
          child: Text(
            label,
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          current,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          previous,
          style: const TextStyle(color: AppTheme.textMuted),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppTheme.neonPurple.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            change,
            style: const TextStyle(
              color: AppTheme.electricViolet,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
