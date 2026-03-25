import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_ui.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/services/chat_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/presence_service.dart';
import '../../../shared/services/typing_service.dart';
import '../../../shared/widgets/amor_loader.dart';
import '../../profile/models/profile_model.dart';

class ChatDetailArgs {
  const ChatDetailArgs({required this.profile});

  final AmityProfile profile;
}

// ─────────────────────────────────────────────
// TYPING INDICATOR — Premium glass dots
// ─────────────────────────────────────────────
class _TypingIndicator extends StatefulWidget {
  const _TypingIndicator({
    required this.name,
    required this.topMargin,
  });

  final String name;
  final double topMargin;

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
      duration: const Duration(milliseconds: 1400),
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
    final maxBubbleWidth =
        (MediaQuery.sizeOf(context).width * 0.75).clamp(200, 340).toDouble();

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxBubbleWidth),
            child: Container(
              margin: EdgeInsets.only(top: widget.topMargin, bottom: 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  decoration: BoxDecoration(
                    // Match incoming bubble feel while staying lightweight.
                    color: AppThemeKit.surface.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.035),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                        spreadRadius: 0,
                      ),
                    ],
                    border: Border.all(
                      color: Colors.white.withOpacity(0.5),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.name.trim().isNotEmpty) ...[
                        Text(
                          '${widget.name} is typing…',
                          style: AppThemeKit.caption.copyWith(
                            fontSize: 12,
                            color:
                                AppThemeKit.textSecondary.withOpacity(0.42),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      _buildDot(0),
                      const SizedBox(width: 4),
                      _buildDot(1),
                      const SizedBox(width: 4),
                      _buildDot(2),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDot(int index) {
    final delay = index * (1.0 / 3.5);
    final raw = (_controller.value - delay) % 1.0;
    // Normalise to a 0→1→0 bounce
    final t = (raw < 0.5) ? raw * 2 : (1.0 - raw) * 2;
    final scale = 0.7 + (t * 0.45);
    final opacity = 0.35 + (t * 0.65);
    // Subtle float: −3px at peak
    final yOffset = -(t * 3.0);

    return Transform.translate(
      offset: Offset(0, yOffset),
      child: Transform.scale(
        scale: scale,
        child: Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color:
                AppThemeKit.lavender.withOpacity(opacity.clamp(0.35, 0.85)),
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// APP BAR — Live presence dot + hierarchy
// ─────────────────────────────────────────────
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
      centerTitle: false,
      automaticallyImplyLeading: false,
      elevation: 0,
      backgroundColor: AppThemeKit.surface,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(0.5),
        child: Container(
          height: 0.5,
          color: Colors.black.withOpacity(0.06),
        ),
      ),
      title: Stack(
        alignment: Alignment.center,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                profile.name,
                style: AppThemeKit.bodyLarge.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppThemeKit.textPrimary,
                  fontSize: 17,
                  letterSpacing: -0.2,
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
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.pop(context),
            ),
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

  Widget _baseSubtitle({String? status, bool isOnline = false, bool isRecent = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${profile.branch} · ${profile.year}',
          style: AppThemeKit.caption.copyWith(
            color: AppThemeKit.textSecondary.withOpacity(0.55),
            fontSize: 11.5,
            letterSpacing: 0.1,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (status != null) ...[
          const SizedBox(width: 6),
          // Live presence dot
          AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isOnline
                  ? const Color(0xFF34C759) // iOS green
                  : AppThemeKit.textSecondary.withOpacity(0.35),
              boxShadow: isOnline
                  ? [
                      BoxShadow(
                        color: const Color(0xFF34C759).withOpacity(0.5),
                        blurRadius: 4,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(width: 4),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 300),
            style: AppThemeKit.caption.copyWith(
              color: isOnline
                  ? const Color(0xFF34C759)
                  : AppThemeKit.rosePink.withOpacity(0.65),
              fontSize: 11,
              fontWeight: FontWeight.w400,
            ),
            child: Text(
              status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoadingPrefs || !showOnlineStatus) {
      return Padding(
        padding: const EdgeInsets.only(top: 3),
        child: _baseSubtitle(),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('presence')
            .doc(profile.id)
            .snapshots(),
        builder: (context, presenceSnapshot) {
          if (!presenceSnapshot.hasData || !presenceSnapshot.data!.exists) {
            return _baseSubtitle();
          }

          final data =
              presenceSnapshot.data!.data() as Map<String, dynamic>?;
          if (data == null) return _baseSubtitle();

          final isOnline = data['isOnline'] as bool? ?? false;
          final otherUserShowOnlineStatus =
              data['showOnlineStatus'] as bool? ?? true;
          final lastActiveAt = data['lastActiveAt'] as Timestamp? ??
              data['lastActive'] as Timestamp?;

          if (!otherUserShowOnlineStatus) return _baseSubtitle();

          final presenceService = PresenceService();
          final presenceLabel = presenceService.getPresenceLabel(
            currentUserShowOnlineStatus: showOnlineStatus,
            otherUserShowOnlineStatus: otherUserShowOnlineStatus,
            isOnline: isOnline,
            lastActiveAt: lastActiveAt,
          );

          if (presenceLabel == null) return _baseSubtitle();

          if (presenceLabel == 'online') {
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: _baseSubtitle(
                status: 'Online now',
                isOnline: true,
              ),
            );
          } else if (presenceLabel == 'recent') {
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: _baseSubtitle(
                status: 'Recently active',
                isRecent: true,
              ),
            );
          }
          return _baseSubtitle();
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────
// INPUT BAR — Floating, focus glow, send pop
// ─────────────────────────────────────────────
class _StableInputBar extends StatefulWidget {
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
  State<_StableInputBar> createState() => _StableInputBarState();
}

class _StableInputBarState extends State<_StableInputBar>
    with SingleTickerProviderStateMixin {
  final FocusNode _focusNode = FocusNode();
  bool _isFocused = false;
  bool _isButtonPressed = false;

  late AnimationController _sendController;
  late Animation<double> _sendScale;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      setState(() => _isFocused = _focusNode.hasFocus);
    });

    _sendController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      reverseDuration: const Duration(milliseconds: 180),
    );
    _sendScale = Tween<double>(begin: 1.0, end: 0.88).animate(
      CurvedAnimation(parent: _sendController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _sendController.dispose();
    super.dispose();
  }

  void _handleSendTap() async {
    await _sendController.forward();
    await _sendController.reverse();
    widget.onSend();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      // Slight floating shadow from below
      decoration: BoxDecoration(
        color: AppThemeKit.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.07),
            blurRadius: 20,
            offset: const Offset(0, -4),
            spreadRadius: 0,
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, -1),
            spreadRadius: 0,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  decoration: BoxDecoration(
                    color: AppThemeKit.surfaceVariant,
                    borderRadius: BorderRadius.circular(26),
                    // Focus glow
                    boxShadow: _isFocused
                        ? [
                            BoxShadow(
                              color: const Color(0xFFA78BFA).withOpacity(0.12),
                              blurRadius: 12,
                              spreadRadius: 1,
                              offset: Offset.zero,
                            ),
                          ]
                        : [],
                    border: Border.all(
                      color: _isFocused
                          ? const Color(0xFFA78BFA).withOpacity(0.35)
                          : Colors.transparent,
                      width: 1,
                    ),
                  ),
                  child: TextField(
                    controller: widget.controller,
                    focusNode: _focusNode,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) {
                      if (widget.controller.text.trim().isNotEmpty &&
                          !widget.isSending) {
                        _handleSendTap();
                      }
                    },
                    onChanged: (text) {
                      widget.onTypingChanged(text.isNotEmpty);
                    },
                    minLines: 1,
                    maxLines: 4,
                    style: AppThemeKit.bodyMedium.copyWith(
                      fontSize: 15,
                      height: 1.45,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Message…',
                      hintStyle: AppThemeKit.placeholderText.copyWith(
                        fontSize: 15,
                        color: AppThemeKit.textSecondary.withOpacity(0.45),
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      isDense: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: widget.controller,
                builder: (context, value, _) {
                  final canSend =
                      value.text.trim().isNotEmpty && !widget.isSending;
                  return ScaleTransition(
                    scale: _sendScale,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      curve: Curves.easeOut,
                      transform: Matrix4.translationValues(
                        0,
                        _isButtonPressed ? -1.5 : 0,
                        0,
                      ),
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        gradient: canSend
                            ? const LinearGradient(
                                colors: [
                                  Color(0xFFBFA6F6),
                                  Color(0xFFA78BFA),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                            : null,
                        color: canSend
                            ? null
                            : const Color(0xFFE6E1EF),
                        borderRadius: BorderRadius.circular(23),
                        boxShadow: canSend
                            ? [
                                BoxShadow(
                                  color: const Color(
                                    0xFFA78BFA,
                                  ).withOpacity(0.25),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                  spreadRadius: 0,
                                ),
                              ]
                            : null,
                      ),
                      child: Material(
                        color: Colors.transparent,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: widget.isSending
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
                            : InkResponse(
                                onTap: canSend ? _handleSendTap : null,
                                onHighlightChanged: canSend
                                    ? (isPressed) {
                                        if (_isButtonPressed != isPressed) {
                                          setState(
                                            () => _isButtonPressed = isPressed,
                                          );
                                        }
                                      }
                                    : null,
                                containedInkWell: true,
                                highlightShape: BoxShape.circle,
                                radius: 16,
                                splashColor:
                                    AppThemeKit.onPrimary.withOpacity(0.14),
                                highlightColor:
                                    AppThemeKit.onPrimary.withOpacity(0.08),
                                child: Center(
                                  child: Icon(
                                    Icons.arrow_upward_rounded,
                                    color: canSend
                                        ? AppThemeKit.onPrimary
                                        : AppThemeKit.onPrimary.withOpacity(
                                            0.45,
                                          ),
                                    size: 21,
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

// ─────────────────────────────────────────────
// MESSAGE BUBBLE — Animated entry + gradient
// ─────────────────────────────────────────────
class _AnimatedMessageBubble extends StatefulWidget {
  const _AnimatedMessageBubble({
    required this.key,
    required this.message,
    required this.fromMe,
    required this.isFirst,
    required this.isSameSender,
    required this.shouldAnimate,
  }) : super(key: key);

  @override
  final Key key;
  final ChatMessage message;
  final bool fromMe;
  final bool isFirst;
  final bool isSameSender;
  final bool shouldAnimate;

  @override
  State<_AnimatedMessageBubble> createState() =>
      _AnimatedMessageBubbleState();
}

class _AnimatedMessageBubbleState extends State<_AnimatedMessageBubble>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _opacity;
  late Animation<Offset> _slide;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _opacity = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut)
        .drive(Tween(begin: 0.0, end: 1.0));
    _slide = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic).drive(
      Tween(
        begin: Offset(0, widget.fromMe ? 0.15 : 0.12),
        end: Offset.zero,
      ),
    );
    _scale = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack).drive(
      Tween(begin: widget.fromMe ? 0.92 : 0.96, end: 1.0),
    );

    if (widget.shouldAnimate) {
      // Tiny stagger so rapid messages don't all pop at once
      Future.delayed(const Duration(milliseconds: 20), () {
        if (mounted) _ctrl.forward();
      });
    } else {
      _ctrl.value = 1.0;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maxBubbleWidth =
        (MediaQuery.sizeOf(context).width * 0.75).clamp(200, 340).toDouble();
    final outgoingStart = Color.lerp(
      const Color(0xFFE9D8FD),
      Colors.white,
      0.12,
    )!;
    final outgoingEnd = Color.lerp(
      const Color(0xFFDCCBFF),
      Colors.white,
      0.12,
    )!;
    const outgoingTextColor = Color(0xFF3A2E4F);
    final bubbleRadius = BorderRadius.only(
      topLeft: const Radius.circular(22),
      topRight: const Radius.circular(22),
      bottomLeft: widget.fromMe
          ? const Radius.circular(22)
          : const Radius.circular(6),
      bottomRight: widget.fromMe
          ? const Radius.circular(6)
          : const Radius.circular(22),
    );

    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: ScaleTransition(
          scale: _scale,
          alignment: widget.fromMe
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: Align(
            alignment: widget.fromMe
                ? Alignment.centerRight
                : Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxBubbleWidth),
              child: Container(
                margin: EdgeInsets.only(
                  bottom: 6,
                  top: widget.isFirst
                      ? 0
                      : (widget.isSameSender ? 4 : 10),
                ),
                decoration: BoxDecoration(
                  gradient: widget.fromMe
                      ? LinearGradient(
                          colors: [
                            outgoingStart,
                            outgoingEnd,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : LinearGradient(
                          colors: [
                            AppThemeKit.surface,
                            Color.lerp(AppThemeKit.surface,
                                AppThemeKit.surfaceVariant, 0.35)!,
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                  borderRadius: bubbleRadius,
                  boxShadow: [
                    BoxShadow(
                      color: widget.fromMe
                          ? Colors.black.withOpacity(0.08)
                          : Colors.black.withOpacity(0.05),
                      blurRadius: widget.fromMe ? 14 : 8,
                      offset: const Offset(0, 3),
                      spreadRadius: 0,
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 11,
                      ),
                      child: Text(
                        widget.message.text,
                        style: AppThemeKit.bodyMedium.copyWith(
                          color: widget.fromMe
                              ? outgoingTextColor
                              : AppThemeKit.textPrimary,
                          fontSize: 15,
                          height: 1.45,
                          letterSpacing: 0.1,
                        ),
                        softWrap: true,
                      ),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: bubbleRadius,
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.center,
                              colors: [
                                Colors.white.withOpacity(0.05),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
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
}

// ─────────────────────────────────────────────
// MAIN SCREEN
// ─────────────────────────────────────────────
class ChatDetailScreen extends StatefulWidget {
  const ChatDetailScreen({super.key, required this.args});

  final ChatDetailArgs args;

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen>
    with WidgetsBindingObserver {
  final ScrollController _scroll = ScrollController();
  final ChatService _chatService = ChatService();
  final AuthService _authService = AuthService();
  final TypingService _typingService = TypingService();

  bool _isSending = false;
  bool _showOnlineStatus = true;
  bool _isLoadingPrefs = true;
  bool _isNearBottom = true;
  bool _wasTypingBefore = false;
  String? _lastMessageId;
  String? _lastIncomingNotifyMessageId;
  late final TextEditingController _inputController;
  String? _currentChatId;
  bool _hasInitializedMessageBaseline = false;
  bool _isAppResumed = true;

  // Track which message IDs have already been rendered (no re-animate)
  final Set<String> _renderedMessageIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isAppResumed =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _inputController = TextEditingController();

    final uid = _authService.currentUser?.uid ?? '';
    final other = widget.args.profile.id;
    final ids = [uid, other]..sort();
    _currentChatId = '${ids[0]}_${ids[1]}';

    _loadOnlineStatusPref();
    _scroll.addListener(_onScroll);
    _markChatAsRead();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final maxScroll = position.maxScrollExtent;
    final currentScroll = position.pixels;
    const threshold = 100.0;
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

      await chatRef.set({'unreadCount': 0}, SetOptions(merge: true));
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppResumed = state == AppLifecycleState.resumed;
  }

  bool get _isChatScreenVisible {
    final route = ModalRoute.of(context);
    return mounted && _isAppResumed && (route?.isCurrent ?? true);
  }

  void _playSendSuccessSound() {
    unawaited(SystemSound.play(SystemSoundType.click));
  }

  void _playIncomingMessageSound() {
    if (!_isChatScreenVisible) return;
    unawaited(SystemSound.play(SystemSoundType.click));
  }

  void _notifyIncomingMessage({
    required String messageId,
    required bool isNearBottom,
  }) {
    if (!_isChatScreenVisible) return;
    if (_lastIncomingNotifyMessageId == messageId) return;
    _lastIncomingNotifyMessageId = messageId;

    _playIncomingMessageSound();
    if (isNearBottom) {
      HapticFeedback.selectionClick();
    }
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

    // Haptic feedback on send
    HapticFeedback.lightImpact();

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

    setState(() => _isSending = true);
    _inputController.clear();

    try {
      await _chatService.sendMessage(widget.args.profile.id, text);
      _playSendSuccessSound();
      FocusScope.of(context).unfocus();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scrollToBottom(force: true);
        }
      });
    } catch (e) {
      if (mounted) {
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send message: ${e.toString()}'),
            backgroundColor: AppThemeKit.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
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
      // Premium-neutral background with no visible tint shift.
      backgroundColor: const Color(0xFFF9F7F8),
      extendBodyBehindAppBar: false,
      appBar: _StableAppBar(
        profile: profile,
        showOnlineStatus: _showOnlineStatus,
        isLoadingPrefs: _isLoadingPrefs,
      ),
      body: ColoredBox(
        color: const Color(0xFFF9F7F8),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: StreamBuilder<List<ChatMessage>>(
                  stream: _chatService.getMessages(profile.id),
                  builder: (context, snapshot) {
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
                            Icon(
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
                                setState(() => _lastMessageId = null);
                              },
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      );
                    }

                    final messages = snapshot.data ?? [];

                    if (messages.isEmpty) {
                      return _EmptyConversationState(
                        name: profile.name,
                      );
                    }

                    final lastMessage =
                        messages.isNotEmpty ? messages.last : null;
                    final lastMessageId = lastMessage?.id;
                    final hasNewMessage = lastMessageId != null &&
                        lastMessageId != _lastMessageId;

                    if (hasNewMessage) {
                      final isInitialMessageSnapshot =
                          !_hasInitializedMessageBaseline;
                      _lastMessageId = lastMessageId;
                      final isFromMe = lastMessage?.from == currentUid;
                      final shouldAutoScroll = isFromMe || _isNearBottom;

                      if (!isInitialMessageSnapshot && !isFromMe) {
                        _notifyIncomingMessage(
                          messageId: lastMessageId,
                          isNearBottom: _isNearBottom,
                        );
                      }

                      if (shouldAutoScroll && _scroll.hasClients) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted && _scroll.hasClients) {
                            _scrollToBottom(
                                animate: !isFromMe, force: isFromMe);
                          }
                        });
                      }
                    }

                    if (!_hasInitializedMessageBaseline && messages.isNotEmpty) {
                      _hasInitializedMessageBaseline = true;

                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (_scroll.hasClients) {
                          _scroll.jumpTo(_scroll.position.maxScrollExtent);
                        }
                      });
                    }

                    // Determine which messages are "new" (need animation)
                    final newIds = <String>{};
                    for (final m in messages) {
                      if (!_renderedMessageIds.contains(m.id)) {
                        newIds.add(m.id);
                      }
                    }
                    // Mark all as rendered after this frame
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        _renderedMessageIds
                            .addAll(messages.map((m) => m.id));
                      }
                    });

                    Widget messageList({required bool isTyping}) {
                      return ScrollConfiguration(
                        // iOS-style bounce, no glow
                        behavior: _NoGlowScrollBehavior(),
                        child: ListView.builder(
                          controller: _scroll,
                          physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics(),
                          ),
                          padding:
                              const EdgeInsets.fromLTRB(16, 20, 16, 12),
                          itemCount: messages.length + (isTyping ? 1 : 0),
                          reverse: false,
                          cacheExtent: 600,
                          itemBuilder: (context, index) {
                            if (index == messages.length && isTyping) {
                              final isSameSenderAsPrevious = messages.isNotEmpty &&
                                  messages.last.from == profile.id;
                              final topMargin = messages.isEmpty
                                  ? 0.0
                                  : (isSameSenderAsPrevious ? 4.0 : 10.0);
                              return _TypingIndicator(
                                name: profile.name,
                                topMargin: topMargin,
                              );
                            }

                            final m = messages[index];
                            final fromMe = m.from == currentUid;
                            final isSameSender = index > 0 &&
                                messages[index - 1].from == m.from;
                            final shouldAnimate = newIds.contains(m.id);

                            return _AnimatedMessageBubble(
                              key: Key(m.id),
                              message: m,
                              fromMe: fromMe,
                              isFirst: index == 0,
                              isSameSender: isSameSender,
                              shouldAnimate: shouldAnimate,
                            );
                          },
                        ),
                      );
                    }

                    if (_currentChatId == null) {
                      _wasTypingBefore = false;
                      return messageList(isTyping: false);
                    }

                    return StreamBuilder<bool>(
                      stream: _typingService.isOtherUserTyping(
                        chatId: _currentChatId!,
                        otherUserId: profile.id,
                      ),
                      builder: (context, typingSnapshot) {
                        final isTyping = typingSnapshot.data == true;

                        if (isTyping && !_wasTypingBefore) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted && _scroll.hasClients) {
                              _scroll.animateTo(
                                _scroll.position.maxScrollExtent,
                                duration: const Duration(milliseconds: 250),
                                curve: Curves.easeOut,
                              );
                            }
                          });
                        }

                        _wasTypingBefore = isTyping;
                        return messageList(isTyping: isTyping);
                      },
                    );
                  },
                ),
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
      ),
    );
  }
}

// ─────────────────────────────────────────────
// SCROLL BEHAVIOUR — No overscroll glow
// ─────────────────────────────────────────────
class _NoGlowScrollBehavior extends ScrollBehavior {
  @override
  Widget buildOverscrollIndicator(
      BuildContext context, Widget child, ScrollableDetails details) {
    return child;
  }
}

// ─────────────────────────────────────────────
// EMPTY STATE — Romantic, emotional
// ─────────────────────────────────────────────
class _EmptyConversationState extends StatefulWidget {
  const _EmptyConversationState({required this.name});

  final String name;

  @override
  State<_EmptyConversationState> createState() =>
      _EmptyConversationStateState();
}

class _EmptyConversationStateState extends State<_EmptyConversationState>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _opacity;
  late Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _opacity =
        CurvedAnimation(parent: _ctrl, curve: Curves.easeOut)
            .drive(Tween(begin: 0.0, end: 1.0));
    _slide =
        CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic)
            .drive(Tween(begin: const Offset(0, 0.08), end: Offset.zero));
    Future.delayed(const Duration(milliseconds: 120), () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Soft decorative icon
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        AppThemeKit.rosePink.withOpacity(0.15),
                        AppThemeKit.lavender.withOpacity(0.15),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Icon(
                    Icons.favorite_border_rounded,
                    color: AppThemeKit.rosePink.withOpacity(0.55),
                    size: 30,
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  'Your story starts here',
                  textAlign: TextAlign.center,
                  style: AppThemeKit.bodyLarge.copyWith(
                    color: AppThemeKit.textPrimary.withOpacity(0.82),
                    fontWeight: FontWeight.w600,
                    fontSize: 18,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'One message can change everything.\nSay something to ${widget.name}.',
                  textAlign: TextAlign.center,
                  style: AppThemeKit.bodySmall.copyWith(
                    color: AppThemeKit.textSecondary.withOpacity(0.6),
                    fontSize: 14,
                    height: 1.55,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}