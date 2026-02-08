import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_ui.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/services/chat_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/presence_service.dart';
import '../../../shared/services/typing_service.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/amor_loader.dart';
import '../../profile/models/profile_model.dart';

class ChatDetailArgs {
  const ChatDetailArgs({required this.profile});

  final AmityProfile profile;
}

class _TypingIndicator extends StatefulWidget {
  const _TypingIndicator();

  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Padding(
          padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: AppThemeKit.surface,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 6,
                      offset: const Offset(0, 1),
                      spreadRadius: 0,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Typing',
                      style: AppThemeKit.bodySmall.copyWith(
                        color: AppThemeKit.textSecondary.withOpacity(0.7),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(width: 4),
                    _buildDot(0),
                    const SizedBox(width: 2),
                    _buildDot(1),
                    const SizedBox(width: 2),
                    _buildDot(2),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDot(int index) {
    final delay = index * 0.2;
    final value = (_controller.value + delay) % 1.0;
    final opacity = (value < 0.5) ? 0.3 + (value * 1.4) : 1.0 - ((value - 0.5) * 1.4);
    
    return Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(
        color: AppThemeKit.lavender.withOpacity(opacity.clamp(0.3, 1.0)),
        shape: BoxShape.circle,
      ),
    );
  }
}

class _StableAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _StableAppBar({
    required this.profile,
    required this.showOnlineStatus,
    required this.isLoadingPrefs,
  });

  final AmityProfile profile;
  final bool showOnlineStatus;
  final bool isLoadingPrefs;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      elevation: 0,
      backgroundColor: AppThemeKit.surface,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            profile.name,
            style: AppThemeKit.bodyLarge.copyWith(
              fontWeight: FontWeight.w600,
              color: AppThemeKit.textPrimary,
              fontSize: 17,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          _AppBarSubtitle(
            profile: profile,
            showOnlineStatus: showOnlineStatus,
            isLoadingPrefs: isLoadingPrefs,
          ),
        ],
      ),
    );
  }
}

class _AppBarSubtitle extends StatelessWidget {
  const _AppBarSubtitle({
    required this.profile,
    required this.showOnlineStatus,
    required this.isLoadingPrefs,
  });

  final AmityProfile profile;
  final bool showOnlineStatus;
  final bool isLoadingPrefs;

  @override
  Widget build(BuildContext context) {
    if (isLoadingPrefs) {
      return Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          '${profile.branch} • ${profile.year}',
          style: AppThemeKit.caption.copyWith(
            color: AppThemeKit.textSecondary.withOpacity(0.7),
            fontSize: 11.5,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }

    if (!showOnlineStatus) {
      return Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          '${profile.branch} • ${profile.year}',
          style: AppThemeKit.caption.copyWith(
            color: AppThemeKit.textSecondary.withOpacity(0.7),
            fontSize: 11.5,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('presence')
          .doc(profile.id)
          .snapshots(),
      builder: (context, presenceSnapshot) {
        if (!presenceSnapshot.hasData || !presenceSnapshot.data!.exists) {
          return Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              '${profile.branch} • ${profile.year}',
              style: AppThemeKit.caption.copyWith(
                color: AppThemeKit.textSecondary.withOpacity(0.7),
                fontSize: 11.5,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          );
        }

        final data = presenceSnapshot.data!.data() as Map<String, dynamic>?;
        if (data == null) {
          return Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              '${profile.branch} • ${profile.year}',
              style: AppThemeKit.caption.copyWith(
                color: AppThemeKit.textSecondary.withOpacity(0.7),
                fontSize: 11.5,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          );
        }

        final isOnline = data['isOnline'] as bool? ?? false;
        final otherUserShowOnlineStatus = data['showOnlineStatus'] as bool? ?? true;
        final lastActiveAt = data['lastActiveAt'] as Timestamp? ?? 
                            data['lastActive'] as Timestamp?;

        if (!otherUserShowOnlineStatus) {
          return Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              '${profile.branch} • ${profile.year}',
              style: AppThemeKit.caption.copyWith(
                color: AppThemeKit.textSecondary.withOpacity(0.7),
                fontSize: 11.5,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          );
        }

        final presenceService = PresenceService();
        final presenceLabel = presenceService.getPresenceLabel(
          currentUserShowOnlineStatus: showOnlineStatus,
          otherUserShowOnlineStatus: otherUserShowOnlineStatus,
          isOnline: isOnline,
          lastActiveAt: lastActiveAt,
        );

        if (presenceLabel == null) {
          return Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              '${profile.branch} • ${profile.year}',
              style: AppThemeKit.caption.copyWith(
                color: AppThemeKit.textSecondary.withOpacity(0.7),
                fontSize: 11.5,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          );
        }

        String statusText;
        if (presenceLabel == "online") {
          statusText = "Online now";
        } else if (presenceLabel == "recent") {
          statusText = "Recently active";
        } else {
          return Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              '${profile.branch} • ${profile.year}',
              style: AppThemeKit.caption.copyWith(
                color: AppThemeKit.textSecondary.withOpacity(0.7),
                fontSize: 11.5,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${profile.branch} • ${profile.year}',
                style: AppThemeKit.caption.copyWith(
                  color: AppThemeKit.textSecondary.withOpacity(0.7),
                  fontSize: 11.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(width: 6),
              Text(
                statusText,
                style: AppThemeKit.caption.copyWith(
                  color: AppThemeKit.rosePink.withOpacity(0.75),
                  fontSize: 11,
                  fontWeight: FontWeight.w300,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StableInputBar extends StatelessWidget {
  const _StableInputBar({
    required this.controller,
    required this.onSend,
    required this.isSending,
    required this.onTypingChanged,
  });

  final TextEditingController controller;
  final VoidCallback onSend;
  final bool isSending;
  final Function(bool) onTypingChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppThemeKit.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 16,
            offset: const Offset(0, -2),
            spreadRadius: 0,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: AppThemeKit.surfaceVariant,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: TextField(
                    controller: controller,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) {
                      if (controller.text.trim().isNotEmpty && !isSending) {
                        onSend();
                      }
                    },
                    onChanged: (text) {
                      onTypingChanged(text.isNotEmpty);
                    },
                    minLines: 1,
                    maxLines: 4,
                    style: AppThemeKit.bodyMedium.copyWith(
                      fontSize: 15,
                      height: 1.4,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Message',
                      hintStyle: AppThemeKit.placeholderText.copyWith(
                        fontSize: 15,
                        color: AppThemeKit.textSecondary.withOpacity(0.6),
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      isDense: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) {
                  final canSend = value.text.trim().isNotEmpty && !isSending;
                  return AnimatedContainer(
                    duration: AppUI.fast,
                    curve: Curves.easeOut,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: canSend ? onSend : null,
                        borderRadius: BorderRadius.circular(24),
                        child: AnimatedScale(
                          scale: canSend ? 1.0 : 0.95,
                          duration: AppUI.fast,
                          curve: Curves.easeOut,
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: canSend
                                  ? AppThemeKit.rosePink
                                  : AppThemeKit.rosePink.withOpacity(0.3),
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: canSend
                                  ? [
                                      BoxShadow(
                                        color: AppThemeKit.rosePink
                                            .withOpacity(0.2),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                        spreadRadius: 0,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: isSending
                                ? const Center(
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: AmorLoader(
                                        size: 16,
                                        color: AppThemeKit.onPrimary,
                                      ),
                                    ),
                                  )
                                : Icon(
                                    Icons.send_rounded,
                                    color: canSend
                                        ? AppThemeKit.onPrimary
                                        : AppThemeKit.onPrimary
                                            .withOpacity(0.5),
                                    size: 22,
                                  ),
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
      ),
    );
  }
}

class ChatDetailScreen extends StatefulWidget {
  const ChatDetailScreen({super.key, required this.args});

  final ChatDetailArgs args;

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final ScrollController _scroll = ScrollController();
  final ChatService _chatService = ChatService();
  final AuthService _authService = AuthService();
  final TypingService _typingService = TypingService();
  
  bool _isSending = false;
  bool _showOnlineStatus = true;
  bool _isLoadingPrefs = true;
  bool _isNearBottom = true;
  String? _lastMessageId;
  late final TextEditingController _inputController;
  String? _currentChatId;

  @override
  void initState() {
    super.initState();
    _inputController = TextEditingController();

    // ✅ MICRO-OPTIMIZATION: Calculate chat ID once in initState
    final uid = _authService.currentUser?.uid ?? '';
    final other = widget.args.profile.id;
    final ids = [uid, other]..sort();
    _currentChatId = '${ids[0]}_${ids[1]}';

    _loadOnlineStatusPref();
    _scroll.addListener(_onScroll);
    _markChatAsRead();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final maxScroll = position.maxScrollExtent;
    final currentScroll = position.pixels;
    final threshold = 100.0;
    final wasNearBottom = _isNearBottom;
    final isNearBottomNow = (maxScroll - currentScroll) <= threshold;
    
    if (wasNearBottom != isNearBottomNow) {
      setState(() {
        _isNearBottom = isNearBottomNow;
      });
    }
  }

  Future<void> _loadOnlineStatusPref() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _showOnlineStatus = prefs.getBool('showOnlineStatus') ?? true;
        _isLoadingPrefs = false;
      });
    }
  }

  Future<void> _markChatAsRead() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return;
      
      final otherUserId = widget.args.profile.id;
      final chatRef = FirebaseFirestore.instance
          .collection('userChats')
          .doc(currentUid)
          .collection('chats')
          .doc(otherUserId);
      
      await chatRef.set({
        'unreadCount': 0,
      }, SetOptions(merge: true));
    } catch (_) {
      // Silently fail
    }
  }

  @override
  void dispose() {
    // Stop typing when leaving chat
    if (_currentChatId != null) {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid != null) {
        _typingService.setTyping(
          chatId: _currentChatId!,
          userId: currentUid,
          isTyping: false,
        );
      }
    }
    
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _inputController.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool animate = true, bool force = false}) {
    if (!_scroll.hasClients) return;
    
    if (force || _isNearBottom) {
      if (animate) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: AppUI.med,
          curve: AppUI.curve,
        );
      } else {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    }
  }

  Future<void> _send() async {
    if (_isSending) return;
    
    final text = _inputController.text.trim();
    if (text.isEmpty) return;

    // Stop typing when sending
    if (_currentChatId != null) {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid != null) {
        _typingService.setTyping(
          chatId: _currentChatId!,
          userId: currentUid,
          isTyping: false,
        );
      }
    }

    setState(() {
      _isSending = true;
    });
    
    _inputController.clear();

    try {
      await _chatService.sendMessage(widget.args.profile.id, text);
      FocusScope.of(context).unfocus();
      
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scrollToBottom(force: true);
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send message: ${e.toString()}'),
            backgroundColor: AppThemeKit.error,
          ),
        );
        _inputController.text = text;
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.args.profile;
    final currentUid = _authService.currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: AppThemeKit.background,
      appBar: _StableAppBar(
        profile: profile,
        showOnlineStatus: _showOnlineStatus,
        isLoadingPrefs: _isLoadingPrefs,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<List<ChatMessage>>(
                stream: _chatService.getMessages(profile.id),
                builder: (context, snapshot) {
                  // Premium loading: single centered loader, hide UI
                  if (snapshot.connectionState == ConnectionState.waiting && 
                      snapshot.data == null) {
                    return const Center(
                      child: AmorLoader(fullScreen: true),
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: AppThemeKit.error,
                            size: 48,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Unable to load messages',
                            style: AppThemeKit.bodyMedium.copyWith(
                              color: AppThemeKit.error,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Check your connection and try again',
                            style: AppThemeKit.bodySmall.copyWith(
                              color: AppThemeKit.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () {
                              setState(() {
                                _lastMessageId = null;
                              });
                            },
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    );
                  }

                  final messages = snapshot.data ?? [];

                  if (messages.isEmpty) {
                    return const AppEmptyState(
                      icon: Icons.waving_hand_rounded,
                      title: 'Say hi',
                      subtitle:
                          'Start the conversation. Your first message can be simple—"Hey!" works.',
                    );
                  }

                  final lastMessage = messages.isNotEmpty ? messages.last : null;
                  final lastMessageId = lastMessage?.id;
                  
                  final hasNewMessage =
                      lastMessageId != null &&
                      lastMessageId != _lastMessageId;
                  
                  if (hasNewMessage) {
                    _lastMessageId = lastMessageId;
                    
                    final isFromMe = lastMessage?.from == currentUid;
                    final shouldAutoScroll = isFromMe || _isNearBottom;
                    
                    if (shouldAutoScroll && _scroll.hasClients) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && _scroll.hasClients) {
                          _scrollToBottom(animate: !isFromMe, force: isFromMe);
                        }
                      });
                    }
                  }

                  return ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
                    itemCount: messages.length,
                    reverse: false,
                    cacheExtent: 500,
                    itemBuilder: (context, index) {
                      final m = messages[index];
                      final fromMe = m.from == currentUid;
                      final maxBubbleWidth =
                          (MediaQuery.sizeOf(context).width * 0.75)
                              .clamp(200, 340)
                              .toDouble();

                      return Align(
                        alignment: fromMe
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxBubbleWidth),
                          child: Container(
                            key: Key(m.id),
                            margin: EdgeInsets.only(
                              bottom: 8,
                              top: index == 0 ? 0 : 8,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: fromMe
                                  ? AppThemeKit.rosePink
                                  : AppThemeKit.surface,
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(20),
                                topRight: const Radius.circular(20),
                                bottomLeft: fromMe
                                    ? const Radius.circular(20)
                                    : const Radius.circular(4),
                                bottomRight: fromMe
                                    ? const Radius.circular(4)
                                    : const Radius.circular(20),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: fromMe
                                      ? AppThemeKit.rosePink.withOpacity(0.12)
                                      : Colors.black.withOpacity(0.03),
                                  blurRadius: fromMe ? 10 : 6,
                                  offset: const Offset(0, 2),
                                  spreadRadius: 0,
                                ),
                              ],
                            ),
                            child: Text(
                              m.text,
                              style: AppThemeKit.bodyMedium.copyWith(
                                color: fromMe
                                    ? AppThemeKit.onPrimary
                                    : AppThemeKit.textPrimary,
                                fontSize: 15,
                                height: 1.4,
                                letterSpacing: 0.1,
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
            // Real typing indicator using TypingService
            _currentChatId == null
                ? const SizedBox.shrink()
                : StreamBuilder<bool>(
                    stream: _typingService.isOtherUserTyping(
                      chatId: _currentChatId!,
                      otherUserId: profile.id,
                    ),
                    builder: (context, snapshot) {
                      final isTyping = snapshot.data == true;
                      return AnimatedOpacity(
                        opacity: isTyping ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 200),
                        child: isTyping
                            ? const _TypingIndicator()
                            : const SizedBox.shrink(),
                      );
                    },
                  ),
            _StableInputBar(
              controller: _inputController,
              onSend: _send,
              isSending: _isSending,
              onTypingChanged: (isTyping) {
                if (_currentChatId != null && currentUid.isNotEmpty) {
                  _typingService.setTyping(
                    chatId: _currentChatId!,
                    userId: currentUid,
                    isTyping: isTyping,
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}