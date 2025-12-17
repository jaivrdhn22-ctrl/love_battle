import 'package:flutter/material.dart';

import '../../../core/state/social_state.dart';
import '../../../core/constants/app_ui.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../profile/models/profile_model.dart';

class ChatDetailArgs {
  const ChatDetailArgs({required this.profile});

  final AmityProfile profile;
}

class ChatDetailScreen extends StatefulWidget {
  const ChatDetailScreen({super.key, required this.args});

  final ChatDetailArgs args;

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  late final TextEditingController _composer;
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _composer = TextEditingController();
  }

  @override
  void dispose() {
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final text = _composer.text;
    _composer.clear();
    socialState.sendMessage(widget.args.profile.id, text);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: AppUI.med,
        curve: AppUI.curve,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = widget.args.profile;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(profile.name),
            Text(
              '${profile.branch} • ${profile.year}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: AnimatedBuilder(
                animation: socialState,
                builder: (context, _) {
                  final messages = socialState.threadFor(profile.id);
                  if (messages.isEmpty) {
                    return const AppEmptyState(
                      icon: Icons.waving_hand_rounded,
                      title: 'Say hi',
                      subtitle:
                          'Start the conversation. Your first message can be simple—“Hey!” works.',
                    );
                  }

                  return ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final m = messages[index];
                      final align =
                          m.fromMe ? Alignment.centerRight : Alignment.centerLeft;
                      final bg = m.fromMe
                          ? theme.colorScheme.primaryContainer
                          : theme.colorScheme.surfaceContainerHighest;
                      final fg = m.fromMe
                          ? theme.colorScheme.onPrimaryContainer
                          : theme.colorScheme.onSurface;
                      final maxBubbleWidth =
                          (MediaQuery.sizeOf(context).width * 0.78)
                              .clamp(220, 360)
                              .toDouble();

                      return Align(
                        alignment: align,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxBubbleWidth),
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              m.text,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: fg,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _composer,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Message',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _composer,
                    builder: (context, value, _) {
                      final canSend = value.text.trim().isNotEmpty;
                      return FilledButton(
                        onPressed: canSend ? _send : null,
                        child: const Icon(Icons.send_rounded),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}


