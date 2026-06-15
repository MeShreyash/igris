import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/assistant_chat.dart';
import '../providers/igris_app_state.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/add_goal_modal.dart';
import '../widgets/add_task_modal.dart';
import '../widgets/assistant_action_card.dart';
import '../widgets/section_panel.dart';

const _suggestedCommands = [
  'Plan my day',
  'What should I do now?',
  'Reschedule today',
  'Is today overloaded?',
  'Break down a goal',
  'Move skipped tasks to Queue',
];

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final ApiService _apiService = ApiService();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<IgrisAppState>().loadRemoteTasks();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 960;
    final chatPanel = SectionPanel(
      child: Column(
        children: [
          _AssistantHeader(isSending: _isSending),
          const SizedBox(height: 18),
          Expanded(
            child: _messages.isEmpty && !_isSending
                ? _AssistantEmptyState(onCommand: _sendText)
                : ListView.separated(
                    controller: _scrollController,
                    itemCount: _messages.length + (_isSending ? 1 : 0),
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      if (index == _messages.length) {
                        return const _AssistantThinkingBubble();
                      }
                      final message = _messages[index];
                      return _AssistantMessageBubble(
                        message: message,
                        onOption: _sendClarification,
                        onCancelConfirmation: () => _cancelConfirmation(index),
                        onRetry: message.retryText == null
                            ? null
                            : () => _sendText(message.retryText!),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 14),
          _Composer(
            controller: _controller,
            isSending: _isSending,
            onSend: _sendMessage,
          ),
        ],
      ),
    );

    final operatorPanel = SectionPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Operate Igris',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Plan, reschedule, and execute using validated actions.',
            style: TextStyle(color: AppTheme.textMuted, height: 1.4),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final command in _suggestedCommands)
                ActionChip(
                  onPressed: _isSending ? null : () => _sendText(command),
                  avatar: Icon(_commandIcon(command), size: 16),
                  label: Text(command),
                ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(color: AppTheme.line),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: () => AddTaskModal.show(context),
                icon: const Icon(Icons.add_task_rounded),
                label: const Text('Create Task'),
              ),
              OutlinedButton.icon(
                onPressed: () => AddGoalModal.show(context),
                icon: const Icon(Icons.flag_outlined),
                label: const Text('Create Goal'),
              ),
            ],
          ),
        ],
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(isWide ? 36 : 20, 18, isWide ? 36 : 20, 24),
      child: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 7, child: chatPanel),
                const SizedBox(width: 18),
                Expanded(flex: 4, child: operatorPanel),
              ],
            )
          : Column(
              children: [
                Expanded(child: chatPanel),
                const SizedBox(height: 14),
                operatorPanel,
              ],
            ),
    );
  }

  Future<void> _sendMessage() => _sendText(_controller.text);

  Future<void> _sendText(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _isSending) return;

    setState(() {
      _isSending = true;
      _messages.add(_ChatMessage(role: _ChatRole.user, text: text));
      _controller.clear();
    });
    _scrollToBottom();

    try {
      final response = await _apiService.sendAssistantMessage(text);
      if (!mounted) return;
      if (response.actions.isNotEmpty || response.timelineUpdated) {
        await context.read<IgrisAppState>().refreshRemoteTasks();
      }
      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatMessage(
            role: _ChatRole.assistant,
            text: response.reply,
            actions: response.actions,
            requiresConfirmation: response.requiresConfirmation,
            clarificationOptions: response.clarificationOptions,
            timelineUpdated: response.timelineUpdated,
          ),
        );
        _isSending = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatMessage(
            role: _ChatRole.assistant,
            text: _friendlyError(error),
            isError: true,
            retryText: text,
          ),
        );
        _isSending = false;
      });
    }
    _scrollToBottom();
  }

  Future<void> _sendClarification(String option, bool destructive) {
    return _sendText(destructive ? 'Delete task $option' : option);
  }

  void _cancelConfirmation(int index) {
    setState(() {
      _messages[index] = _messages[index].copyWith(
        requiresConfirmation: false,
        clarificationOptions: const [],
      );
      _messages.add(
        const _ChatMessage(
          role: _ChatRole.assistant,
          text: 'Action cancelled. No changes were applied.',
        ),
      );
    });
    _scrollToBottom();
  }

  String _friendlyError(Object error) {
    if (error is ApiException && error.isSchedulerBusy) {
      return 'The scheduler is busy. Nothing was lost. Try again in a moment.';
    }
    if (error is ApiException) {
      return error.message;
    }
    return 'I could not reach the assistant backend. Check the connection and try again.';
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }
}

class _AssistantHeader extends StatelessWidget {
  const _AssistantHeader({required this.isSending});

  final bool isSending;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Assistant',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                    ),
              ),
              const SizedBox(height: 6),
              const Text(
                'A validated operator for tasks, goals, and your timeline.',
                style: TextStyle(color: AppTheme.textMuted),
              ),
            ],
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: (isSending ? AppTheme.softBlue : AppTheme.neonPurple)
                .withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            isSending ? 'Working' : 'Ready',
            style: TextStyle(
              color: isSending ? AppTheme.softBlue : AppTheme.electricViolet,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _AssistantEmptyState extends StatelessWidget {
  const _AssistantEmptyState({required this.onCommand});

  final Future<void> Function(String) onCommand;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.neonPurple.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.auto_awesome_outlined,
                color: AppTheme.electricViolet,
                size: 28,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'I can help you plan, reschedule, and execute your day.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: _suggestedCommands
                  .take(4)
                  .map(
                    (command) => ActionChip(
                      onPressed: () => onCommand(command),
                      label: Text(command),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssistantMessageBubble extends StatelessWidget {
  const _AssistantMessageBubble({
    required this.message,
    required this.onOption,
    required this.onCancelConfirmation,
    this.onRetry,
  });

  final _ChatMessage message;
  final Future<void> Function(String, bool) onOption;
  final VoidCallback onCancelConfirmation;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == _ChatRole.user;
    final borderColor = message.isError
        ? const Color(0xFFE57373).withValues(alpha: 0.38)
        : isUser
            ? AppTheme.electricViolet.withValues(alpha: 0.35)
            : AppTheme.line;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: isUser
                ? AppTheme.electricViolet.withValues(alpha: 0.12)
                : AppTheme.panelAlt,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(message.text, style: const TextStyle(height: 1.45)),
              if (message.timelineUpdated) ...[
                const SizedBox(height: 10),
                const _TimelineUpdatedChip(),
              ],
              if (message.actions.isNotEmpty) ...[
                const SizedBox(height: 12),
                for (final action in message.actions) ...[
                  AssistantActionCard(action: action),
                  const SizedBox(height: 8),
                ],
              ],
              if (message.clarificationOptions.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: message.clarificationOptions
                      .map(
                        (option) => ActionChip(
                          onPressed: () =>
                              onOption(option, message.requiresConfirmation),
                          label: Text(option),
                        ),
                      )
                      .toList(),
                ),
              ],
              if (message.requiresConfirmation) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      Icons.shield_outlined,
                      color: Color(0xFFF6C85F),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Select the exact item to confirm, or cancel.',
                        style:
                            TextStyle(color: AppTheme.textMuted, fontSize: 12),
                      ),
                    ),
                    TextButton(
                      onPressed: onCancelConfirmation,
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              ],
              if (onRetry != null) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TimelineUpdatedChip extends StatelessWidget {
  const _TimelineUpdatedChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.softBlue.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Text(
        'Timeline synced',
        style: TextStyle(
          color: AppTheme.softBlue,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _AssistantThinkingBubble extends StatelessWidget {
  const _AssistantThinkingBubble();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.isSending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool isSending;
  final Future<void> Function() onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.panelAlt,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              enabled: !isSending,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              decoration: const InputDecoration(
                hintText: 'Ask Igris to apply an action...',
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(width: 10),
          IconButton.filled(
            onPressed: isSending ? null : onSend,
            icon: const Icon(Icons.send_rounded),
            tooltip: 'Send',
          ),
        ],
      ),
    );
  }
}

enum _ChatRole { user, assistant }

class _ChatMessage {
  const _ChatMessage({
    required this.role,
    required this.text,
    this.actions = const [],
    this.requiresConfirmation = false,
    this.clarificationOptions = const [],
    this.timelineUpdated = false,
    this.isError = false,
    this.retryText,
  });

  final _ChatRole role;
  final String text;
  final List<AssistantAction> actions;
  final bool requiresConfirmation;
  final List<String> clarificationOptions;
  final bool timelineUpdated;
  final bool isError;
  final String? retryText;

  _ChatMessage copyWith({
    bool? requiresConfirmation,
    List<String>? clarificationOptions,
  }) {
    return _ChatMessage(
      role: role,
      text: text,
      actions: actions,
      requiresConfirmation: requiresConfirmation ?? this.requiresConfirmation,
      clarificationOptions: clarificationOptions ?? this.clarificationOptions,
      timelineUpdated: timelineUpdated,
      isError: isError,
      retryText: retryText,
    );
  }
}

IconData _commandIcon(String command) {
  if (command.startsWith('Plan')) return Icons.event_available_outlined;
  if (command.startsWith('What')) return Icons.play_arrow_rounded;
  if (command.startsWith('Reschedule')) return Icons.auto_fix_high_rounded;
  if (command.contains('overloaded')) return Icons.monitor_heart_outlined;
  if (command.startsWith('Break')) return Icons.account_tree_outlined;
  return Icons.inventory_2_outlined;
}
