import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/assistant_chat.dart';
import '../providers/igris_app_state.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/add_goal_modal.dart';
import '../widgets/add_task_modal.dart';
import '../widgets/section_panel.dart';

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final ApiService _apiService = ApiService();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<_ChatMessage> _messages = const [
    _ChatMessage(
      role: _ChatRole.assistant,
      text:
          'I can create tasks, update schedules, delete tasks, and create goals. Tell me what you want changed.',
    ),
  ].toList();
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
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Assistant',
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.8,
                              ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Chat with Igris to manage tasks, goals, and scheduling.',
                      style: TextStyle(color: AppTheme.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.separated(
              controller: _scrollController,
              itemCount: _messages.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final message = _messages[index];
                return Align(
                  alignment: message.role == _ChatRole.user
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: message.role == _ChatRole.user
                            ? AppTheme.electricViolet.withValues(alpha: 0.12)
                            : AppTheme.panelAlt,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: message.role == _ChatRole.user
                              ? AppTheme.electricViolet.withValues(alpha: 0.35)
                              : AppTheme.line,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            message.text,
                            style: const TextStyle(height: 1.5),
                          ),
                          if (message.actions.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: message.actions
                                  .map(
                                    (action) => Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.panel
                                            .withValues(alpha: 0.8),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border:
                                            Border.all(color: AppTheme.line),
                                      ),
                                      child: Text(
                                        action.summary,
                                        style: const TextStyle(
                                          color: AppTheme.textMuted,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          _Composer(
            controller: _controller,
            isSending: _isSending,
            onSend: _sendMessage,
          ),
        ],
      ),
    );

    final quickActions = SectionPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quick actions',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 12,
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
          const SizedBox(height: 18),
          const Text(
            'Try: “Add a task to study quant at 8 PM” or “Delete task Founder Deep Work”.',
            style: TextStyle(
              color: AppTheme.textMuted,
              height: 1.5,
            ),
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
                Expanded(flex: 4, child: quickActions),
              ],
            )
          : Column(
              children: [
                Expanded(child: chatPanel),
                const SizedBox(height: 18),
                quickActions,
              ],
            ),
    );
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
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
      context.read<IgrisAppState>().syncRemoteSnapshot(
            tasks: response.tasks,
            goals: response.goals,
          );
      setState(() {
        _messages.add(
          _ChatMessage(
            role: _ChatRole.assistant,
            text: response.reply,
            actions: response.actions,
          ),
        );
        _isSending = false;
      });
      _scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatMessage(
            role: _ChatRole.assistant,
            text: 'I could not reach the assistant backend right now.\n$error',
          ),
        );
        _isSending = false;
      });
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 80,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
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
      padding: const EdgeInsets.all(12),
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
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              decoration: const InputDecoration(
                hintText: 'Tell Igris what to change...',
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: isSending ? null : onSend,
            child: isSending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_rounded),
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
  });

  final _ChatRole role;
  final String text;
  final List<AssistantAction> actions;
}
