import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_ui.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/services/chat_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/presence_service.dart';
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
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              profile.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            FutureBuilder<bool>(
              future: SharedPreferences.getInstance().then((prefs) => prefs.getBool('showOnlineStatus') ?? true),
              builder: (context, prefsSnapshot) {
                final currentUserShowOnlineStatus = prefsSnapshot.data ?? true;
                if (!currentUserShowOnlineStatus) {
                  return Text(
                    '${profile.branch} • ${profile.year}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  );
                }
                return StreamBuilder<DocumentSnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('presence')
                      .doc(profile.id)
                      .snapshots(),
                  builder: (context, presenceSnapshot) {
                    if (!presenceSnapshot.hasData || !presenceSnapshot.data!.exists) {
                      return Text(
                        '${profile.branch} • ${profile.year}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      );
                    }

                    final data = presenceSnapshot.data!.data() as Map<String, dynamic>?;
                    if (data == null) {
                      return Text(
                        '${profile.branch} • ${profile.year}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      );
                    }

                    final isOnline = data['isOnline'] as bool? ?? false;
                    final otherUserShowOnlineStatus = data['showOnlineStatus'] as bool? ?? true;
                    final lastActiveAt = data['lastActiveAt'] as Timestamp? ?? 
                                        data['lastActive'] as Timestamp?;

                    final presenceService = PresenceService();
                    final presenceLabel = presenceService.getPresenceLabel(
                      currentUserShowOnlineStatus: currentUserShowOnlineStatus,
                      otherUserShowOnlineStatus: otherUserShowOnlineStatus,
                      isOnline: isOnline,
                      lastActiveAt: lastActiveAt,
                    );

                    if (presenceLabel == null) {
                      return Text(
                        '${profile.branch} • ${profile.year}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      );
                    }

                    String statusText;
                    if (presenceLabel == "online") {
                      statusText = "Online now";
                    } else if (presenceLabel == "recent") {
                      statusText = "Recently active";
                    } else {
                      return Text(
                        '${profile.branch} • ${profile.year}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      );
                    }

                    return Row(
                      children: [
                        Text(
                          '${profile.branch} • ${profile.year}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          statusText,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.primary.withOpacity(0.7),
                            fontSize: 11,
                            fontWeight: FontWeight.w400,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    );
                  },
                );
              },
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
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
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
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.05),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              m.text,
                              style: AppThemeKit.bodyMedium.copyWith(
                                color: fg,
                              ),
                              softWrap: true,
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
                  // Call CTA with lavender tint
                  IconButton(
                    onPressed: () {
                      // TODO: Implement call functionality
                    },
                    icon: const Icon(Icons.call_rounded),
                    color: AppThemeKit.lavender,
                    style: IconButton.styleFrom(
                      backgroundColor: AppThemeKit.lavenderLight,
                    ),
                  ),
                  const SizedBox(width: 6),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _composer,
                    builder: (context, value, _) {
                      final canSend = value.text.trim().isNotEmpty && !_isSending;
                      return FilledButton(
                        onPressed: canSend ? _send : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppThemeKit.rosePink,
                          foregroundColor: AppThemeKit.onPrimary,
                        ),
                        child: _isSending
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppThemeKit.onPrimary,
                                ),
                              )
                            : const Icon(Icons.send_rounded),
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


