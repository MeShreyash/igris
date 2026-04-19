import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/igris_app_state.dart';
import '../theme/app_theme.dart';
import 'glow_button.dart';

class VoiceModal extends StatefulWidget {
  const VoiceModal({super.key});

  @override
  State<VoiceModal> createState() => _VoiceModalState();
}

class _VoiceModalState extends State<VoiceModal> {
  late String _selectedCommand;

  @override
  void initState() {
    super.initState();
    _selectedCommand = IgrisAppState.defaultSampleCommand;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await context
          .read<IgrisAppState>()
          .beginVoiceSession(simulatedTranscript: _selectedCommand);
    });
  }

  @override
  void dispose() {
    context.read<IgrisAppState>().stopListeningSimulation();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<IgrisAppState>();
    final size = MediaQuery.sizeOf(context);
    final isWide = size.width > 720;
    final waveform = state.generateWaveformSamples();
    final intent = state.lastIntent;
    final result = state.lastAssistantResult;
    final timer = state.timerSnapshot;

    return Center(
      child: Container(
        width: isWide ? 640 : double.infinity,
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTheme.panel,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(
            color: AppTheme.neonPurple.withValues(alpha: 0.32),
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.neonPurple.withValues(alpha: 0.16),
              blurRadius: 36,
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              blurRadius: 32,
              offset: const Offset(0, 18),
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mic Assistant',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          state.isListening
                              ? 'Listening for task, schedule, and timer commands.'
                              : 'Review the command before applying it.',
                          style: const TextStyle(color: AppTheme.textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _Waveform(samples: waveform),
              const SizedBox(height: 20),
              _Panel(
                title: 'Transcript',
                child: Text(
                  state.liveTranscript.isEmpty
                      ? 'Awaiting transcription...'
                      : state.liveTranscript,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: IgrisAppState.sampleCommands
                    .map(
                      (command) => _PromptChip(
                        label: command,
                        selected: command == _selectedCommand,
                        onTap: () async {
                          setState(() => _selectedCommand = command);
                          await context.read<IgrisAppState>().beginVoiceSession(
                                simulatedTranscript: command,
                              );
                        },
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 18),
              if (intent != null)
                _Panel(
                  title: 'Intent',
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _MetaPill(label: intent.label),
                      _MetaPill(
                        label:
                            'Confidence ${(intent.confidence * 100).round()}%',
                      ),
                      if (intent.taskTitle != null)
                        _MetaPill(label: 'Task ${intent.taskTitle}'),
                      if (intent.referenceTaskTitle != null)
                        _MetaPill(label: 'Target ${intent.referenceTaskTitle}'),
                    ],
                  ),
                ),
              if (intent != null) const SizedBox(height: 16),
              if (timer.totalSeconds > 0 || timer.isPaused)
                _Panel(
                  title: 'Timer',
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              timer.phaseLabel,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              timer.taskTitle ?? 'General focus block',
                              style: const TextStyle(color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        timer.remainingLabel,
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.electricViolet,
                                ),
                      ),
                    ],
                  ),
                ),
              if (timer.totalSeconds > 0 || timer.isPaused)
                const SizedBox(height: 16),
              if (result != null || state.assistantMessage != null)
                _Panel(
                  title: 'Assistant',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.assistantMessage ?? result?.message ?? '',
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          height: 1.5,
                        ),
                      ),
                      if (state.assistantFollowUp != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          state.assistantFollowUp!,
                          style: const TextStyle(
                            color: AppTheme.softBlue,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (state.scheduledNotifications.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        ...state.scheduledNotifications.take(2).map(
                              (item) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(
                                  '${item.isAlarm ? 'Alarm' : 'Reminder'} • ${item.title} • ${DateFormat('dd MMM, hh:mm a').format(item.scheduledFor)}',
                                  style: const TextStyle(
                                    color: AppTheme.textMuted,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 24),
              Row(
                children: [
                  GlowButton(
                    icon: state.isListening
                        ? Icons.hearing_rounded
                        : Icons.mic_none_rounded,
                    onTap: () async {
                      await context.read<IgrisAppState>().beginVoiceSession(
                            simulatedTranscript: _selectedCommand,
                          );
                    },
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: FilledButton(
                      onPressed: () async {
                        await context
                            .read<IgrisAppState>()
                            .executeVoiceTranscript(
                              state.liveTranscript.isEmpty
                                  ? _selectedCommand
                                  : state.liveTranscript,
                            );
                      },
                      child: Text(
                        state.isProcessingVoice
                            ? 'Listening...'
                            : 'Run command',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Waveform extends StatelessWidget {
  const _Waveform({required this.samples});

  final List<double> samples;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 84,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: samples
            .map(
              (sample) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Align(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 16 + (sample * 52),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        gradient: const LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [AppTheme.neonPurple, AppTheme.softBlue],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.neonPurple.withValues(alpha: 0.18),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.panelAlt,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: AppTheme.textMuted,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _PromptChip extends StatelessWidget {
  const _PromptChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.neonPurple.withValues(alpha: 0.12)
              : AppTheme.panelAlt,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppTheme.neonPurple.withValues(alpha: 0.42)
                : AppTheme.line,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppTheme.textPrimary : AppTheme.textMuted,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.panel,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.line),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppTheme.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
