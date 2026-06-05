import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/chat_service.dart';
import '../../../shared/services/match_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/presence_indicator.dart';
import '../../../shared/widgets/amor_loader.dart';
import 'chat_detail_screen.dart';
import 'khat_request_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  DESIGN TOKENS — all tuning in one place
// ─────────────────────────────────────────────────────────────────────────────
class _DT {
  // Card
  static const double cardRadius = 28;
  static const double cardPad = 18;
  static const double cardGap = 12;

  // Avatar
  static const double avatarOuter = 64;
  static const double avatarInner = 59;
  static const double avatarRing = 2.5;

  // Spark header capsule
  static const Color sparkA = Color(0xFFFF7B54);
  static const Color sparkB = Color(0xFFFFB347);

  // Unread badge gradient
  static const Color badgeA = Color(0xFFE8557A);
  static const Color badgeB = Color(0xFFFF8C69);

  // Animation
  static const Duration itemReveal = Duration(milliseconds: 480);
  static const Duration itemStagger = Duration(milliseconds: 55);
}

// ─────────────────────────────────────────────────────────────────────────────
//  ChatsScreen
// ─────────────────────────────────────────────────────────────────────────────
class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen>
    with SingleTickerProviderStateMixin {
  late bool _currentUserShowOnlineStatus;
  bool _isLoadingPrivacySetting = true;

  @override
  void initState() {
    super.initState();
    _loadCurrentUserPrivacySetting();
  }

  Future<void> _loadCurrentUserPrivacySetting() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _currentUserShowOnlineStatus = prefs.getBool('showOnlineStatus') ?? true;
      setState(() => _isLoadingPrivacySetting = false);
    } catch (_) {
      setState(() {
        _currentUserShowOnlineStatus = true;
        _isLoadingPrivacySetting = false;
      });
    }
  }

  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);
    if (difference.inDays == 0) {
      final hour = timestamp.hour.toString().padLeft(2, '0');
      final minute = timestamp.minute.toString().padLeft(2, '0');
      return '$hour:$minute';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return days[timestamp.weekday - 1];
    } else {
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May',
        'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      return '${months[timestamp.month - 1]} ${timestamp.day}';
    }
  }

  Future<void> _markChatAsRead(
      String currentUserId, String otherUserId) async {
    try {
      await FirebaseFirestore.instance
          .collection('userChats')
          .doc(currentUserId)
          .collection('chats')
          .doc(otherUserId)
          .set({'unreadCount': 0}, SetOptions(merge: true));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final chatService = ChatService();
    final userService = UserService();
    final matchService = MatchService();
    final authService = AuthService();
    final currentUserId = authService.currentUser?.uid ?? '';

    if (_isLoadingPrivacySetting) {
      return const Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(child: AmorLoader(fullScreen: true)),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: _PremiumAppBar(context: context),
        body: Stack(
          children: [
            _AtmosphericBackground(primary: context.colors.primary),
            SafeArea(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: chatService.getChats(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      snapshot.data == null) {
                    return const Center(child: AmorLoader(fullScreen: true));
                  }

                  if (snapshot.hasError) {
                    return _ErrorView(context: context);
                  }

                  final chats = snapshot.data ?? [];
                  final sparkChats = chats
                      .where((c) =>
                          c['isSpark'] == true &&
                          c['isMatched'] == false &&
                          c['isIncomingKhat'] == true)
                      .toList();
                  final normalChats = chats
                      .where((c) => c['isMatched'] == true)
                      .toList();

                  if (sparkChats.isEmpty && normalChats.isEmpty) {
                    return const AppEmptyState(
                      icon: Icons.chat_bubble_rounded,
                      title: 'No chats yet',
                      subtitle:
                          'Your conversations will show up here after you get a mutual match.',
                    );
                  }

                  int globalIndex = 0;
                  final List<Widget> listItems = [];

                  if (sparkChats.isNotEmpty) {
                    listItems.add(
                      _RevealItem(
                        index: globalIndex++,
                        child: _SparkSectionHeader(),
                      ),
                    );
                    listItems.add(const SizedBox(height: 14));

                    for (final chat in sparkChats) {
                      listItems.add(
                        _RevealItem(
                          index: globalIndex++,
                          child: _ChatListItem(
                            otherUserId: chat['otherUserId'],
                            lastMessage: chat['lastMessage'],
                            currentUserId: currentUserId,
                            unreadCount: chat['unreadCount'],
                            lastMessageAt:
                                (chat['lastMessageAt'] as Timestamp?)
                                    ?.toDate(),
                            userService: userService,
                            matchService: matchService,
                            formatTimestamp: _formatTimestamp,
                            currentUserShowOnlineStatus:
                                _currentUserShowOnlineStatus,
                            onTap: () => _markChatAsRead(
                                currentUserId, chat['otherUserId']),
                            isSpark: true,
                          ),
                        ),
                      );
                      listItems.add(SizedBox(height: _DT.cardGap));
                    }
                    listItems.add(const SizedBox(height: 20));
                  }

                  if (normalChats.isNotEmpty) {
                    listItems.add(
                      _RevealItem(
                        index: globalIndex++,
                        child: _SectionLabel(
                          label: 'Messages',
                          context: context,
                        ),
                      ),
                    );
                    listItems.add(const SizedBox(height: 14));

                    for (final chat in normalChats) {
                      listItems.add(
                        _RevealItem(
                          index: globalIndex++,
                          child: _ChatListItem(
                            otherUserId: chat['otherUserId'],
                            lastMessage: chat['lastMessage'],
                            currentUserId: currentUserId,
                            unreadCount: chat['unreadCount'],
                            lastMessageAt:
                                (chat['lastMessageAt'] as Timestamp?)
                                    ?.toDate(),
                            userService: userService,
                            matchService: matchService,
                            formatTimestamp: _formatTimestamp,
                            currentUserShowOnlineStatus:
                                _currentUserShowOnlineStatus,
                            onTap: () => _markChatAsRead(
                                currentUserId, chat['otherUserId']),
                            isSpark: false,
                          ),
                        ),
                      );
                      listItems.add(SizedBox(height: _DT.cardGap));
                    }
                  }

                  listItems.add(const SizedBox(height: 120));

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    physics: const BouncingScrollPhysics(),
                    children: listItems,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  App Bar
//  CHANGES vs original:
//    1. Search button removed entirely
//    2. Title is now centre-aligned (Alignment.center instead of start)
//    3. Tagline text widget removed
// ─────────────────────────────────────────────────────────────────────────────
class _PremiumAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _PremiumAppBar({required this.context});
  final BuildContext context;

  @override
  Size get preferredSize => const Size.fromHeight(72);

  @override
  Widget build(BuildContext ctx) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          height: 72 + MediaQuery.of(ctx).padding.top,
          padding: EdgeInsets.only(
            top: MediaQuery.of(ctx).padding.top,
            left: 24,
            right: 24,
            bottom: 0,
          ),
          decoration: BoxDecoration(
            color: ctx.colors.surface.withOpacity(0.55),
            border: Border(
              bottom: BorderSide(
                color: Colors.white.withOpacity(0.08),
                width: 0.5,
              ),
            ),
          ),
          // Centre the title horizontally
          child: Align(
            alignment: Alignment.center,
            child: Text(
              'Conversations',
              style: AppThemeKit.headlineSmall(ctx).copyWith(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.6,
                color: ctx.colors.textPrimary,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Atmospheric Background  — unchanged
// ─────────────────────────────────────────────────────────────────────────────
class _AtmosphericBackground extends StatelessWidget {
  const _AtmosphericBackground({required this.primary});
  final Color primary;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Stack(
        children: [
          Positioned(
            top: -80,
            right: -60,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    primary.withOpacity(0.14),
                    primary.withOpacity(0.04),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 250,
            left: -100,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _DT.sparkA.withOpacity(0.07),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 400,
            right: -40,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _DT.badgeA.withOpacity(0.06),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Staggered reveal — unchanged
// ─────────────────────────────────────────────────────────────────────────────
class _RevealItem extends StatelessWidget {
  const _RevealItem({required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final delay = _DT.itemStagger * index;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: _DT.itemReveal + delay,
      curve: Curves.easeOutQuart,
      builder: (context, value, child) {
        final delayFraction =
            delay.inMilliseconds / _DT.itemReveal.inMilliseconds;
        final adjusted =
            ((value - delayFraction) / (1.0 - delayFraction)).clamp(0.0, 1.0);
        return Opacity(
          opacity: adjusted,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - adjusted)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Spark section header — unchanged
// ─────────────────────────────────────────────────────────────────────────────
class _SparkSectionHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _DT.sparkA.withOpacity(0.18),
                _DT.sparkB.withOpacity(0.10),
              ],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(50),
            border: Border.all(
              color: _DT.sparkA.withOpacity(0.35),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: _DT.sparkA.withOpacity(0.12),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('💌', style: TextStyle(fontSize: 14)),
              const SizedBox(width: 7),
              ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [_DT.sparkA, _DT.sparkB],
                ).createShader(bounds),
                child: Text(
                  'Khat Requests',
                  style: AppThemeKit.bodySmall(context).copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Section label — unchanged
// ─────────────────────────────────────────────────────────────────────────────
class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label, required this.context});
  final String label;
  final BuildContext context;

  @override
  Widget build(BuildContext ctx) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        label,
        style: AppThemeKit.bodyMedium(ctx).copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: ctx.colors.textSecondary.withOpacity(0.55),
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Error view — unchanged
// ─────────────────────────────────────────────────────────────────────────────
class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.context});
  final BuildContext context;

  @override
  Widget build(BuildContext ctx) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Error loading chats',
            style: AppThemeKit.bodyMedium(ctx).copyWith(
              color: AppThemeKit.error,
            ),
          ),
          const SizedBox(height: 16),
          TextButton(onPressed: () {}, child: const Text('Retry')),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Chat list item — unchanged
// ─────────────────────────────────────────────────────────────────────────────
class _ChatListItem extends StatefulWidget {
  const _ChatListItem({
    required this.otherUserId,
    required this.lastMessage,
    required this.currentUserId,
    required this.unreadCount,
    required this.lastMessageAt,
    required this.userService,
    required this.matchService,
    required this.formatTimestamp,
    required this.currentUserShowOnlineStatus,
    required this.onTap,
    required this.isSpark,
  });

  final String otherUserId;
  final String lastMessage;
  final String currentUserId;
  final int unreadCount;
  final DateTime? lastMessageAt;
  final UserService userService;
  final MatchService matchService;
  final String Function(DateTime) formatTimestamp;
  final bool currentUserShowOnlineStatus;
  final VoidCallback onTap;
  final bool isSpark;

  @override
  State<_ChatListItem> createState() => _ChatListItemState();
}

class _ChatListItemState extends State<_ChatListItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _pressController;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _pressController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(widget.otherUserId)
          .snapshots(),
      builder: (context, userSnapshot) {
        if (userSnapshot.connectionState == ConnectionState.waiting &&
            !userSnapshot.hasData) {
          return const SizedBox.shrink();
        }
        if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
          return const SizedBox.shrink();
        }

        final profile =
            widget.userService.documentToProfile(userSnapshot.data!);
        if (profile == null) return const SizedBox.shrink();

        final avatarUrl = profile.primaryPhotoUrl.trim();

        return AnimatedBuilder(
          animation: _scaleAnim,
          builder: (context, child) => Transform.scale(
            scale: _scaleAnim.value,
            child: child,
          ),
          child: GestureDetector(
            onTapDown: (_) => _pressController.forward(),
            onTapUp: (_) {
              _pressController.reverse();
              HapticFeedback.lightImpact();
              widget.onTap();
              if (widget.isSpark) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => KhatRequestScreen(
                      request: KhatRequest(
                        senderId: profile.uid,
                        senderName: profile.name,
                        senderAvatarUrl: profile.primaryPhotoUrl.trim().isNotEmpty
                            ? profile.primaryPhotoUrl.trim()
                            : null,
                        message: widget.lastMessage.isNotEmpty
                            ? widget.lastMessage
                            : '✨ Someone wrote you a Khat. Tap to read it.',
                        sentAt: widget.lastMessageAt ?? DateTime.now(),
                      ),
                      onAccept: () {
                        Navigator.of(context).pop();
                        AppNavigator.pushNamed(
                          context,
                          AppRoutes.chatDetail,
                          arguments: ChatDetailArgs(profile: profile),
                        );
                      },
                      onIgnore: () async {
                        await ChatService().ignoreSpark(profile.uid);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                    ),
                  ),
                );
              } else {
                AppNavigator.pushNamed(
                  context,
                  AppRoutes.chatDetail,
                  arguments: ChatDetailArgs(profile: profile),
                );
              }
            },
            onTapCancel: () => _pressController.reverse(),
            child: _buildCard(context, avatarUrl, profile),
          ),
        );
      },
    );
  }

  Widget _buildCard(BuildContext context, String avatarUrl, dynamic profile) {
    final hasUnread = widget.unreadCount > 0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(_DT.cardRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(_DT.cardPad),
          decoration: BoxDecoration(
            color: context.colors.surface.withOpacity(0.72),
            borderRadius: BorderRadius.circular(_DT.cardRadius),
            border: Border.all(
              color: widget.isSpark
                  ? _DT.sparkA.withOpacity(0.22)
                  : Colors.white.withOpacity(0.10),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: context.colors.textPrimary.withOpacity(0.05),
                blurRadius: 32,
                spreadRadius: 0,
                offset: const Offset(0, 16),
              ),
              BoxShadow(
                color: (widget.isSpark
                        ? _DT.sparkA
                        : context.colors.primary)
                    .withOpacity(0.05),
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _PremiumAvatar(
                avatarUrl: avatarUrl,
                otherUserId: widget.otherUserId,
                showOnlineStatus: widget.currentUserShowOnlineStatus,
                isSpark: widget.isSpark,
                context: context,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      profile.name,
                      style: AppThemeKit.bodyMedium(context).copyWith(
                        fontSize: 15.5,
                        fontWeight:
                            hasUnread ? FontWeight.w700 : FontWeight.w600,
                        color: context.colors.textPrimary,
                        letterSpacing: -0.4,
                        height: 1.1,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        if (hasUnread)
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [_DT.badgeA, _DT.badgeB],
                              ),
                            ),
                          ),
                        Expanded(
                          child: Text(
                            widget.lastMessage.isNotEmpty
                                ? widget.lastMessage
                                : 'Tap to start chatting ✨',
                            style: AppThemeKit.bodySmall(context).copyWith(
                              fontSize: 13,
                              color: hasUnread
                                  ? context.colors.textPrimary
                                      .withOpacity(0.85)
                                  : context.colors.textSecondary
                                      .withOpacity(0.65),
                              fontWeight: hasUnread
                                  ? FontWeight.w500
                                  : FontWeight.w400,
                              height: 1.3,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.lastMessageAt != null)
                    Text(
                      widget.formatTimestamp(widget.lastMessageAt!),
                      style: AppThemeKit.caption(context).copyWith(
                        fontSize: 11,
                        letterSpacing: 0.1,
                        color: hasUnread
                            ? context.colors.primary.withOpacity(0.85)
                            : context.colors.textSecondary.withOpacity(0.45),
                        fontWeight: hasUnread
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  if (hasUnread) ...[
                    const SizedBox(height: 7),
                    _UnreadBadge(count: widget.unreadCount),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Premium Avatar — unchanged
// ─────────────────────────────────────────────────────────────────────────────
class _PremiumAvatar extends StatelessWidget {
  const _PremiumAvatar({
    required this.avatarUrl,
    required this.otherUserId,
    required this.showOnlineStatus,
    required this.isSpark,
    required this.context,
  });

  final String avatarUrl;
  final String otherUserId;
  final bool showOnlineStatus;
  final bool isSpark;
  final BuildContext context;

  @override
  Widget build(BuildContext ctx) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: _DT.avatarOuter,
          height: _DT.avatarOuter,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: isSpark
                  ? [_DT.sparkA.withOpacity(0.7), _DT.sparkB.withOpacity(0.5)]
                  : [
                      ctx.colors.primary.withOpacity(0.5),
                      ctx.colors.primary.withOpacity(0.15),
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          padding: const EdgeInsets.all(_DT.avatarRing),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ctx.colors.surface,
            ),
            padding: const EdgeInsets.all(2),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ctx.colors.surface.withOpacity(0.6),
                image: avatarUrl.isNotEmpty
                    ? DecorationImage(
                        image: NetworkImage(avatarUrl),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: avatarUrl.isEmpty
                  ? Center(
                      child: Icon(
                        Icons.person_rounded,
                        color: ctx.colors.textSecondary.withOpacity(0.5),
                        size: 26,
                      ),
                    )
                  : null,
            ),
          ),
        ),
        if (showOnlineStatus)
          Positioned(
            bottom: 1,
            right: 1,
            child: _PulsingPresence(
              child: PresenceIndicator(
                userId: otherUserId,
                showOnlineStatus: showOnlineStatus,
              ),
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Pulsing presence — unchanged
// ─────────────────────────────────────────────────────────────────────────────
class _PulsingPresence extends StatefulWidget {
  const _PulsingPresence({required this.child});
  final Widget child;

  @override
  State<_PulsingPresence> createState() => _PulsingPresenceState();
}

class _PulsingPresenceState extends State<_PulsingPresence>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, child) => Transform.scale(
        scale: 1.0 + (_anim.value * 0.12),
        child: child,
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: context.colors.surface,
            width: 2,
          ),
        ),
        child: widget.child,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Unread badge — unchanged
// ─────────────────────────────────────────────────────────────────────────────
class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final label = count > 99 ? '99+' : '$count';
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: count > 9 ? 8 : 6,
        vertical: 3,
      ),
      constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_DT.badgeA, _DT.badgeB],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(50),
        boxShadow: [
          BoxShadow(
            color: _DT.badgeA.withOpacity(0.40),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        child: Text(
          label,
          style: AppThemeKit.caption(context).copyWith(
            fontSize: count > 9 ? 9.5 : 10.5,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: 0.3,
            height: 1,
          ),
        ),
      ),
    );
  }
}