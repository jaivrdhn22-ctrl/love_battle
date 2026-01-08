import 'package:flutter/material.dart';

import '../../../core/constants/app_ui.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/services/chat_service.dart';
import '../../../shared/services/auth_service.dart';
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
  final ChatService _chatService = ChatService();
  final AuthService _authService = AuthService();
  bool _isSending = false;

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

  Future<void> _send() async {
    if (_isSending) return;
    
    final text = _composer.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _isSending = true;
      _composer.clear();
    });

    try {
      await _chatService.sendMessage(widget.args.profile.id, text);
      
      // Scroll to bottom after sending
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: AppUI.med,
          curve: AppUI.curve,
        );
      });
    } catch (e) {
      // Show error and restore text
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send message: ${e.toString()}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
        _composer.text = text;
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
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
              child: StreamBuilder<List<ChatMessage>>(
                stream: _chatService.getMessages(profile.id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Error loading messages',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () {},
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    );
                  }

                  final messages = snapshot.data ?? [];
                  final currentUid = _authService.currentUser?.uid ?? '';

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
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final m = messages[index];
                      final fromMe = m.from == currentUid;
                      final align =
                          fromMe ? Alignment.centerRight : Alignment.centerLeft;
                      // Plain white bubbles, no gradient overload
                      final bg = fromMe
                          ? AppThemeKit.rosePink
                          : AppThemeKit.surface;
                      final fg = fromMe
                          ? AppThemeKit.onPrimary
                          : AppThemeKit.textPrimary;
                      final maxBubbleWidth =
                          (MediaQuery.sizeOf(context).width * 0.78)
                              .clamp(220, 360)
                              .toDouble();

                      return Align(
                        alignment: align,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxBubbleWidth),
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: Colors.black.withOpacity(0.04),
                              ),
                            ),
                            child: Text(
                              m.text,
                              style: AppThemeKit.bodyMedium.copyWith(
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
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _composer,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      minLines: 1,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: 'Message',
                        hintStyle: AppThemeKit.placeholderText,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide(
                            color: theme.colorScheme.primary,
                            width: 1.5,
                          ),
                        ),
                        fillColor: theme.colorScheme.surface,
                        filled: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Call CTA with lavender tint - equal-sized circular container
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppThemeKit.lavenderLight,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          // TODO: Implement call functionality
                        },
                        borderRadius: BorderRadius.circular(24),
                        child: Center(
                          child: Icon(
                            Icons.call_rounded,
                            color: AppThemeKit.lavender,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _composer,
                    builder: (context, value, _) {
                      final canSend = value.text.trim().isNotEmpty && !_isSending;
                      return Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: canSend ? AppThemeKit.lavender : theme.colorScheme.surfaceContainerHighest,
                          shape: BoxShape.circle,
                          boxShadow: canSend ? [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ] : null,
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: canSend ? _send : null,
                            borderRadius: BorderRadius.circular(24),
                            child: Center(
                              child: _isSending
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppThemeKit.onPrimary,
                                      ),
                                    )
                                  : Icon(
                                      Icons.send_rounded,
                                      color: canSend ? AppThemeKit.onSecondary : theme.colorScheme.onSurfaceVariant,
                                      size: 22,
                                    ),
                            ),
                          ),
                        ),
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


