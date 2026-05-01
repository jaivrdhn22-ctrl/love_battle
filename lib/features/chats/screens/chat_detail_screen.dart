import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_ui.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../shared/services/chat_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/match_service.dart';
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
  const _TypingIndicator({required this.name, required this.topMargin});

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
    final maxBubbleWidth = (MediaQuery.sizeOf(context).width * 0.75)
        .clamp(200, 340)
        .toDouble();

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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    // Match incoming bubble feel while staying lightweight.
                    color: context.colors.surface.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: context.colors.textPrimary.withOpacity(0.035),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                        spreadRadius: 0,
                      ),
                    ],
                    border: Border.all(
                      color: context.colors.border.withOpacity(0.5),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.name.trim().isNotEmpty) ...[
                        Text(
                          '${widget.name} is typing…',
                          style: AppThemeKit.caption(context).copyWith(
                            fontSize: 12,
                            color: context.colors.textSecondary.withOpacity(
                              0.42,
                            ),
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
            color: AppThemeKit.lavender.withOpacity(opacity.clamp(0.35, 0.85)),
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
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkChatTopBackground
          : context.colors.surface,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(0.5),
        child: Container(height: 0.5, color: context.colors.border),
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
                style: AppThemeKit.bodyLarge(context).copyWith(
                  fontWeight: FontWeight.w600,
                  color: context.colors.textPrimary,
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
              onPressed: () => AppNavigator.pop(context),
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

  Widget _baseSubtitle(
    BuildContext context, {
    String? status,
    bool isOnline = false,
    bool isRecent = false,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${profile.branch} · ${profile.year}',
          style: AppThemeKit.caption(context).copyWith(
            color: context.colors.textSecondary.withOpacity(0.55),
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
                  ? context.colors.primary
                  : context.colors.textSecondary.withOpacity(0.35),
              boxShadow: isOnline
                  ? [
                      BoxShadow(
                        color: context.colors.primary.withOpacity(0.5),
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
            style: AppThemeKit.caption(context).copyWith(
              color: isOnline
                  ? context.colors.primary
                  : context.colors.textSecondary.withOpacity(0.65),
              fontSize: 11,
              fontWeight: FontWeight.w400,
            ),
            child: Text(status, maxLines: 1, overflow: TextOverflow.ellipsis),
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
        child: _baseSubtitle(context),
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
            return _baseSubtitle(context);
          }

          final data = presenceSnapshot.data!.data() as Map<String, dynamic>?;
          if (data == null) return _baseSubtitle(context);

          final isOnline = data['isOnline'] as bool? ?? false;
          final otherUserShowOnlineStatus =
              data['showOnlineStatus'] as bool? ?? true;
          final lastActiveAt =
              data['lastActiveAt'] as Timestamp? ??
              data['lastActive'] as Timestamp?;

          if (!otherUserShowOnlineStatus) return _baseSubtitle(context);

          final presenceService = PresenceService();
          final presenceLabel = presenceService.getPresenceLabel(
            currentUserShowOnlineStatus: showOnlineStatus,
            otherUserShowOnlineStatus: otherUserShowOnlineStatus,
            isOnline: isOnline,
            lastActiveAt: lastActiveAt,
          );

          if (presenceLabel == null) return _baseSubtitle(context);

          if (presenceLabel == 'online') {
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: _baseSubtitle(
                context,
                status: 'Online now',
                isOnline: true,
              ),
            );
          } else if (presenceLabel == 'recent') {
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: _baseSubtitle(
                context,
                status: 'Recently active',
                isRecent: true,
              ),
            );
          }
          return _baseSubtitle(context);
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
    required this.hintText,
    this.isLocked = false, // true = spark sent, awaiting match response
  });

  final TextEditingController controller;
  final VoidCallback onSend;
  final bool isSending;
  final Function(bool) onTypingChanged;
  final String hintText;
  final bool isLocked;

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
        color: context.colors.surface,
        boxShadow: [
          BoxShadow(
            color: context.colors.textPrimary.withOpacity(0.07),
            blurRadius: 20,
            offset: const Offset(0, -4),
            spreadRadius: 0,
          ),
          BoxShadow(
            color: context.colors.textPrimary.withOpacity(0.02),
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
                    color: context.colors.surface,
                    borderRadius: BorderRadius.circular(26),
                    // Focus glow
                    boxShadow: _isFocused
                        ? [
                            BoxShadow(
                              color: context.colors.primary.withOpacity(0.12),
                              blurRadius: 12,
                              spreadRadius: 1,
                              offset: Offset.zero,
                            ),
                          ]
                        : [],
                    border: Border.all(
                      color: _isFocused
                          ? context.colors.primary.withOpacity(0.35)
                          : Colors.transparent,
                      width: 1,
                    ),
                  ),
                  child: TextField(
                    controller: widget.controller,
                    focusNode: _focusNode,
                    enabled: !widget.isLocked,
                    readOnly: widget.isLocked, // Prevents keyboard from opening when locked
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) {
                      if (!widget.isLocked &&
                          widget.controller.text.trim().isNotEmpty &&
                          !widget.isSending) {
                        _handleSendTap();
                      }
                    },
                    onChanged: (text) {
                      if (!widget.isLocked) widget.onTypingChanged(text.isNotEmpty);
                    },
                    minLines: 1,
                    maxLines: 4,
                    style: AppThemeKit.bodyMedium(context).copyWith(
                      fontSize: 15,
                      height: 1.45,
                      color: context.colors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: widget.isLocked
                          ? 'Waiting for response...'
                          : widget.hintText,
                      hintStyle: AppThemeKit.placeholderText(context).copyWith(
                        fontSize: 15,
                        color: widget.isLocked
                            ? context.colors.textSecondary.withOpacity(0.30)
                            : context.colors.textSecondary.withOpacity(0.45),
                      ),
                      filled: true,
                      fillColor: widget.isLocked
                          ? context.colors.surface.withOpacity(0.55)
                          : context.colors.surface,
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
                      value.text.trim().isNotEmpty &&
                      !widget.isSending &&
                      !widget.isLocked;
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
                            ? AppColors.primaryActionGradient
                            : null,
                        color: canSend ? null : context.colors.border,
                        shape: BoxShape.circle,
                        boxShadow: canSend
                            ? [
                                BoxShadow(
                                  color: const Color(
                                    0xFFFF4D6D,
                                  ).withOpacity(0.35),
                                  blurRadius: 16,
                                  offset: const Offset(0, 3),
                                  spreadRadius: 1,
                                ),
                              ]
                            : null,
                      ),
                      child: Material(
                        color: Colors.transparent,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: widget.isSending
                            ? Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: AmorLoader(
                                    size: 16,
                                    color: context.colors.surface,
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
                                splashColor: context.colors.surface.withOpacity(
                                  0.14,
                                ),
                                highlightColor: context.colors.surface
                                    .withOpacity(0.08),
                                child: Center(
                                  child: Icon(
                                    Icons.arrow_upward_rounded,
                                    color: canSend
                                        ? context.colors.surface
                                        : context.colors.surface.withOpacity(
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
    required this.shouldAnimate,
  }) : super(key: key);

  @override
  final Key key;
  final ChatMessage message;
  final bool fromMe;
  final bool shouldAnimate;

  @override
  State<_AnimatedMessageBubble> createState() => _AnimatedMessageBubbleState();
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
    _opacity = CurvedAnimation(
      parent: _ctrl,
      curve: Curves.easeOut,
    ).drive(Tween(begin: 0.0, end: 1.0));
    _slide = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic).drive(
      Tween(begin: Offset(0, widget.fromMe ? 0.15 : 0.12), end: Offset.zero),
    );
    _scale = CurvedAnimation(
      parent: _ctrl,
      curve: Curves.easeOutBack,
    ).drive(Tween(begin: widget.fromMe ? 0.92 : 0.96, end: 1.0));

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
    final maxBubbleWidth = (MediaQuery.sizeOf(context).width * 0.75)
        .clamp(200, 340)
        .toDouble();
    final bubbleRadius = BorderRadius.only(
      topLeft: const Radius.circular(16),
      topRight: const Radius.circular(16),
      bottomLeft: widget.fromMe
          ? const Radius.circular(16)
          : const Radius.circular(4),
      bottomRight: widget.fromMe
          ? const Radius.circular(4)
          : const Radius.circular(16),
    );
    final bubbleContent = Stack(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(
            widget.message.text,
            style: AppThemeKit.bodyMedium(context).copyWith(
              color: widget.fromMe ? Colors.white : Colors.white70,
              fontSize: 15,
              height: 1.45,
              fontWeight: widget.fromMe ? FontWeight.w500 : FontWeight.w400,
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
                  colors: [Colors.white.withOpacity(0.06), Colors.transparent],
                ),
              ),
            ),
          ),
        ),
      ],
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
                margin: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  gradient: widget.fromMe
                      ? AppColors.primaryActionGradient
                      : null,
                  color: widget.fromMe ? null : Colors.white.withOpacity(0.06),
                  borderRadius: bubbleRadius,
                  border: widget.fromMe
                      ? null
                      : Border.all(color: Colors.white.withOpacity(0.08)),
                  boxShadow: [
                    BoxShadow(
                      color: widget.fromMe
                          ? const Color(0xFFFF4D6D).withOpacity(0.25)
                          : context.colors.textPrimary.withOpacity(0.05),
                      blurRadius: widget.fromMe ? 12 : 8,
                      offset: const Offset(0, 3),
                      spreadRadius: 0,
                    ),
                  ],
                ),
                child: widget.fromMe
                    ? ClipRRect(
                        borderRadius: bubbleRadius,
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                          child: bubbleContent,
                        ),
                      )
                    : bubbleContent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// SPARK BANNER — Premium request header
// ─────────────────────────────────────────────
class _SparkBanner extends StatelessWidget {
  const _SparkBanner({
    required this.onAccept,
    required this.onIgnore,
  });

  final VoidCallback onAccept;
  final VoidCallback onIgnore;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppThemeKit.rosePink.withOpacity(0.13),
            AppThemeKit.lavender.withOpacity(0.13),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppThemeKit.rosePink.withOpacity(0.22),
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: AppThemeKit.rosePink.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                '🔥',
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(width: 7),
              Text(
                'Spark Request',
                style: AppThemeKit.bodyMedium(context).copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: context.colors.textPrimary.withOpacity(0.9),
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'This person used a Spark to message you.',
            style: AppThemeKit.caption(context).copyWith(
              fontSize: 12.5,
              color: context.colors.textSecondary.withOpacity(0.7),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _SparkActionButton(
                  label: '✅  Accept',
                  isPrimary: true,
                  onTap: onAccept,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SparkActionButton(
                  label: '❌  Ignore',
                  isPrimary: false,
                  onTap: onIgnore,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SparkActionButton extends StatelessWidget {
  const _SparkActionButton({
    required this.label,
    required this.isPrimary,
    required this.onTap,
  });

  final String label;
  final bool isPrimary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          gradient: isPrimary ? AppColors.primaryActionGradient : null,
          color: isPrimary ? null : context.colors.border.withOpacity(0.55),
          borderRadius: BorderRadius.circular(12),
          boxShadow: isPrimary
              ? [
                  BoxShadow(
                    color: const Color(0xFFFF4D6D).withOpacity(0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Text(
            label,
            style: AppThemeKit.caption(context).copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isPrimary
                  ? Colors.white
                  : context.colors.textSecondary.withOpacity(0.75),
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
  bool _isAcceptingSpark = false;
  bool _showOnlineStatus = true;
  bool _isLoadingPrefs = true;
  bool _isNearBottom = true;
  bool _wasTypingBefore = false;
  bool _isMatched = false;
  bool _isSparkPending = false;
  String? _lastMessageId;
  String? _lastIncomingNotifyMessageId;
  late final TextEditingController _inputController;
  String? _currentChatId;
  bool _hasInitializedMessageBaseline = false;
  bool _isAppResumed = true;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _chatMetaSub;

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
    _checkMatchStatus();
    _subscribeToChatMeta();
  }

  void _subscribeToChatMeta() {
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) return;

    final otherUserId = widget.args.profile.id;
    _chatMetaSub?.cancel();
    _chatMetaSub = FirebaseFirestore.instance
        .collection('userChats')
        .doc(currentUid)
        .collection('chats')
        .doc(otherUserId)
        .snapshots()
        .listen((snap) {
      final data = snap.data();
      final isSparkPending = data?['isSparkPending'] == true;
      if (!mounted || isSparkPending == _isSparkPending) return;
      setState(() => _isSparkPending = isSparkPending);
    });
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

  Future<void> _checkMatchStatus() async {
    final currentUid = _authService.currentUser?.uid;
    final otherId = widget.args.profile.id;

    if (currentUid == null) return;

    final matched = await MatchService().areMatched(currentUid, otherId);

    if (mounted) {
      setState(() {
        _isMatched = matched;
      });
    }
  }

  // ── Spark: accept → create match, update state in-place ──
  Future<void> _acceptSpark() async {
    if (_isMatched || _isAcceptingSpark) return;
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) return;
    final otherUserId = widget.args.profile.id;
    setState(() => _isAcceptingSpark = true);
    try {
      // Idempotent by design: MatchService uses a deterministic matchId + transaction.
      await MatchService().createMatch(currentUid, otherUserId);

      // Update both users' chat docs so chat lists & detail state stay consistent.
      final firestore = FirebaseFirestore.instance;
      final batch = firestore.batch();

      final myChatRef = firestore
          .collection('userChats')
          .doc(currentUid)
          .collection('chats')
          .doc(otherUserId);
      final theirChatRef = firestore
          .collection('userChats')
          .doc(otherUserId)
          .collection('chats')
          .doc(currentUid);

      batch.set(
        myChatRef,
        {
          'isMatched': true,
          'isSparkPending': false,
        },
        SetOptions(merge: true),
      );
      batch.set(
        theirChatRef,
        {
          'isMatched': true,
          'isSparkPending': false,
        },
        SetOptions(merge: true),
      );

      await batch.commit();

      if (mounted) {
        setState(() {
          _isMatched = true;
        });
      }
    } catch (e) {
      if (mounted) {
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Could not accept Spark. Try again.'),
            backgroundColor: AppThemeKit.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isAcceptingSpark = false);
    }
  }

  // ── Spark: ignore → delete chat entry, pop screen ──
  Future<void> _ignoreSpark() async {
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('userChats')
          .doc(currentUid)
          .collection('chats')
          .doc(widget.args.profile.id)
          .delete();
    } finally {
      if (mounted) AppNavigator.pop(context);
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
    _chatMetaSub?.cancel();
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

  // ── Computed: input is locked when a spark has been sent but not yet ────
  // accepted. Prevents any further typing or sending until matched.
  bool get _isInputLocked => !_isMatched && _isSparkPending;

  Future<void> _send() async {
    if (_isSending || _isInputLocked) return; // Deterministic double-send guard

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
    final currentUid = _authService.currentUser?.uid;
    
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: false,
      appBar: _StableAppBar(
        profile: profile,
        showOnlineStatus: _showOnlineStatus,
        isLoadingPrefs: _isLoadingPrefs,
      ),
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                // ── Spark banner: shown only when not yet matched ──
                Expanded(
                  child: StreamBuilder<List<ChatMessage>>(
                  stream: _chatService.getMessages(profile.id),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        snapshot.data == null) {
                      return const Center(child: AmorLoader(fullScreen: true));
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
                              style: AppThemeKit.bodyMedium(
                                context,
                              ).copyWith(color: AppThemeKit.error),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Check your connection and try again',
                              style: AppThemeKit.bodySmall(
                                context,
                              ).copyWith(color: context.colors.textSecondary),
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

                    // Sender/receiver identity is derived solely from the FIRST message.
                    // Never inferred from a later message, local state, or the isSpark param
                    // passed by the caller — only what Firestore says about message[0].
                    final firstMessage = messages.isNotEmpty ? messages.first : null;
                    final isSparkChat = firstMessage?.isSpark == true;
                    final isSender = firstMessage?.from == currentUid;
                    final isReceiver = firstMessage != null && !isSender;

                    if (messages.isEmpty) {
                      return _EmptyConversationState(name: profile.name);
                    }

                    final lastMessage = messages.isNotEmpty
                        ? messages.last
                        : null;
                    final lastMessageId = lastMessage?.id;
                    final hasNewMessage =
                        lastMessageId != null &&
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
                              animate: !isFromMe,
                              force: isFromMe,
                            );
                          }
                        });
                      }
                    }

                    if (!_hasInitializedMessageBaseline &&
                        messages.isNotEmpty) {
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
                        _renderedMessageIds.addAll(messages.map((m) => m.id));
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
                          padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                          itemCount: messages.length + (isTyping ? 1 : 0),
                          reverse: false,
                          cacheExtent: 600,
                          itemBuilder: (context, index) {
                            if (index == messages.length && isTyping) {
                              final isSameSenderAsPrevious =
                                  messages.isNotEmpty &&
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
                            final shouldAnimate = newIds.contains(m.id);

                            return _AnimatedMessageBubble(
                              key: Key(m.id),
                              message: m,
                              fromMe: fromMe,
                              shouldAnimate: shouldAnimate,
                            );
                          },
                        ),
                      );
                    }

                    if (_currentChatId == null) {
                      _wasTypingBefore = false;
                      return Column(
                        children: [
                          if (isSparkChat && !_isMatched && isReceiver)
                            _SparkBanner(
                              onAccept: _acceptSpark,
                              onIgnore: _ignoreSpark,
                            ),
                          if (isSparkChat && !_isMatched && !isReceiver)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                              child: Text(
                                'Spark sent 🔥 Waiting for response...',
                                style: AppThemeKit.caption(context).copyWith(
                                  color: context.colors.textSecondary.withOpacity(
                                    0.6,
                                  ),
                                ),
                              ),
                            ),
                          Expanded(child: messageList(isTyping: false)),
                        ],
                      );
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
                        return Column(
                          children: [
                            if (isSparkChat && !_isMatched && isReceiver)
                              _SparkBanner(
                                onAccept: _acceptSpark,
                                onIgnore: _ignoreSpark,
                              ),
                            if (isSparkChat && !_isMatched && !isReceiver)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                                child: Text(
                                  'Spark sent 🔥 Waiting for response...',
                                  style: AppThemeKit.caption(context).copyWith(
                                    color: context.colors.textSecondary
                                        .withOpacity(0.6),
                                  ),
                                ),
                              ),
                            Expanded(child: messageList(isTyping: isTyping)),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),

                _StableInputBar(
                  controller: _inputController,
                  onSend: _send,
                  isSending: _isSending,
                  isLocked: _isInputLocked, // ← locks input after spark is sent
                  hintText: _isMatched ? 'Message…' : 'Send a spark ✨',
                  onTypingChanged: (isTyping) {
                    if (_currentChatId != null && currentUid != null && !_isInputLocked) {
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
        ],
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
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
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
    _opacity = CurvedAnimation(
      parent: _ctrl,
      curve: Curves.easeOut,
    ).drive(Tween(begin: 0.0, end: 1.0));
    _slide = CurvedAnimation(
      parent: _ctrl,
      curve: Curves.easeOutCubic,
    ).drive(Tween(begin: const Offset(0, 0.08), end: Offset.zero));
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
                  style: AppThemeKit.bodyLarge(context).copyWith(
                    color: context.colors.textPrimary.withOpacity(0.82),
                    fontWeight: FontWeight.w600,
                    fontSize: 18,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'One message can change everything.\nSay something to ${widget.name}.',
                  textAlign: TextAlign.center,
                  style: AppThemeKit.bodySmall(context).copyWith(
                    color: context.colors.textSecondary.withOpacity(0.6),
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