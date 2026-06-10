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
import '../widgets/khat_modal_sheet.dart';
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

  // Khat Theme Direct Palette
  static const Color khatBg1 = Color(0xFF1E0B2C);
  static const Color khatBg2 = Color(0xFF260E38);
  static const Color khatRose = Color(0xFFE8709A);
  static const Color khatRoseMid = Color(0xFFB3396B);
  static const Color khatGold = Color(0xFFF39C12);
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

    final double horizontalPadding = 20.0;
    final double itemGap = 12.0;
    final double screenWidth = MediaQuery.of(context).size.width - (horizontalPadding * 2);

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
                        child: _SparkSectionHeader(count: sparkChats.length),
                      ),
                    );
                    listItems.add(const SizedBox(height: 16));

                    // Dynamic sizing calculation based on layout rules
                    double cardWidth;
                    double sectionHeight;
                    bool isScrollable = false;

                    if (sparkChats.length == 1) {
                      cardWidth = screenWidth * 0.72; // Centered larger card
                      sectionHeight = cardWidth * 1.05;
                    } else if (sparkChats.length == 2) {
                      cardWidth = (screenWidth - itemGap) / 2; // Symmetric pairs
                      sectionHeight = cardWidth * 1.42;
                    } else {
                      // Max 3 items fully on screen, 4th onwards scrolls horizontally
                      cardWidth = (screenWidth - (itemGap * 2)) / 3;
                      sectionHeight = cardWidth * 1.52;
                      isScrollable = sparkChats.length > 3;
                    }

                    Widget khatLayout;

                    if (!isScrollable) {
                      // Symmetric, static alignment centered or spaced perfectly
                      khatLayout = Row(
                        mainAxisAlignment: sparkChats.length == 1 
                            ? MainAxisAlignment.center 
                            : MainAxisAlignment.spaceBetween,
                        children: List.generate(sparkChats.length, (index) {
                          final chat = sparkChats[index];
                          return _KhatEnvelopeItem(
                            width: cardWidth,
                            height: sectionHeight,
                            otherUserId: chat['otherUserId'],
                            lastMessage: chat['lastMessage'],
                            currentUserId: currentUserId,
                            unreadCount: chat['unreadCount'],
                            lastMessageAt: (chat['lastMessageAt'] as Timestamp?)?.toDate(),
                            userService: userService,
                            matchService: matchService,
                            formatTimestamp: _formatTimestamp,
                            currentUserShowOnlineStatus: _currentUserShowOnlineStatus,
                            onTap: () => _markChatAsRead(currentUserId, chat['otherUserId']),
                          );
                        }),
                      );
                    } else {
                      // Horizontal scroll container when item count exceeds 3
                      khatLayout = SizedBox(
                        height: sectionHeight,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount: sparkChats.length,
                          itemBuilder: (context, index) {
                            final chat = sparkChats[index];
                            return Padding(
                              padding: EdgeInsets.only(
                                right: index == sparkChats.length - 1 ? 0 : itemGap,
                              ),
                              child: _KhatEnvelopeItem(
                                width: cardWidth,
                                height: sectionHeight,
                                otherUserId: chat['otherUserId'],
                                lastMessage: chat['lastMessage'],
                                currentUserId: currentUserId,
                                unreadCount: chat['unreadCount'],
                                lastMessageAt: (chat['lastMessageAt'] as Timestamp?)?.toDate(),
                                userService: userService,
                                matchService: matchService,
                                formatTimestamp: _formatTimestamp,
                                currentUserShowOnlineStatus: _currentUserShowOnlineStatus,
                                onTap: () => _markChatAsRead(currentUserId, chat['otherUserId']),
                              ),
                            );
                          },
                        ),
                      );
                    }

                    listItems.add(
                      _RevealItem(
                        index: globalIndex++,
                        child: khatLayout,
                      ),
                    );
                    listItems.add(const SizedBox(height: 28));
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
                    padding: EdgeInsets.fromLTRB(horizontalPadding, 8, horizontalPadding, 0),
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
//  Atmospheric Background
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
//  Staggered reveal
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
//  Spark section header
// ─────────────────────────────────────────────────────────────────────────────
class _SparkSectionHeader extends StatelessWidget {
  const _SparkSectionHeader({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFF2C141A),
                borderRadius: BorderRadius.circular(50),
                border: Border.all(
                  color: const Color(0xFF5A2330),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('💌', style: TextStyle(fontSize: 12)),
                  const SizedBox(width: 6),
                  Text(
                    'Khat Arrived',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _DT.khatRose.withOpacity(0.95),
                      letterSpacing: 0.1,
                    ),
                  ),
                ],
              ),
            ),
            if (count > 3) ...[
              const Spacer(),
              GestureDetector(
                onTap: () {}, 
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'See All',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFE8557A),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 11,
                      color: const Color(0xFFE8557A).withOpacity(0.8),
                    )
                  ],
                ),
              ),
            ],
          ],
        ),
        
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Section label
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
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: ctx.colors.textSecondary.withOpacity(0.55),
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Error view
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
//  Khat Envelope Item Component (Matches shared picture design)
// ─────────────────────────────────────────────────────────────────────────────
class _KhatEnvelopeItem extends StatefulWidget {
  const _KhatEnvelopeItem({
    required this.width,
    required this.height,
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
  });

  final double width;
  final double height;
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

  @override
  State<_KhatEnvelopeItem> createState() => _KhatEnvelopeItemState();
}

class _KhatEnvelopeItemState extends State<_KhatEnvelopeItem>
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
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.95).animate(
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
          return SizedBox(width: widget.width, height: widget.height);
        }
        if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
          return const SizedBox.shrink();
        }

        final profile = widget.userService.documentToProfile(userSnapshot.data!);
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
              showKhatRequestModal(
                context,
                request: KhatRequest(
                  senderId: profile.uid,
                  senderName: profile.name,
                  senderAvatarUrl: avatarUrl.isNotEmpty ? avatarUrl : null,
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
              );
            },
            onTapCancel: () => _pressController.reverse(),
            child: Container(
              width: widget.width,
              height: widget.height,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF240E1B), Color(0xFF130611)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: const Color(0xFF7E2A43).withOpacity(0.6),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFE8709A).withOpacity(0.08),
                    blurRadius: 20,
                    spreadRadius: 1,
                  )
                ],
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0.25,
                      child: CustomPaint(painter: _SparkleBackgroundPainter()),
                    ),
                  ),
                  
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 12.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Spacer(),
                        Stack(
                          alignment: Alignment.center,
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: widget.width * 0.58,
                              height: widget.width * 0.58,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFFF39C12).withOpacity(0.6),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFF39C12).withOpacity(0.2),
                                    blurRadius: 12,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              padding: const EdgeInsets.all(3),
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  image: avatarUrl.isNotEmpty
                                      ? DecorationImage(
                                          image: NetworkImage(avatarUrl),
                                          fit: BoxFit.cover,
                                        )
                                      : null,
                                ),
                                child: avatarUrl.isEmpty
                                    ? const Center(
                                        child: Icon(Icons.person, color: Colors.white54),
                                      )
                                    : null,
                              ),
                            ),
                            
                            Positioned(
                              bottom: -4,
                              right: 2,
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xFFB32646),
                                  border: Border.all(
                                    color: const Color(0xFFE8709A).withOpacity(0.6),
                                    width: 1,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.4),
                                      blurRadius: 5,
                                      offset: const Offset(0, 2),
                                    )
                                  ]
                                ),
                                child: const Icon(
                                  Icons.favorite_rounded,
                                  color: Color(0xFF240E1B),
                                  size: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        
                        Text(
                          profile.name,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        
                        Text(
                          'Sent you a Khat',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w400,
                            color: Colors.white.withOpacity(0.55),
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: widget.width * 0.16,
                              height: 1,
                              color: Colors.white.withOpacity(0.15),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6.0),
                              child: Icon(
                                Icons.favorite_rounded,
                                size: 8,
                                color: Color(0xFFE8709A),
                              ),
                            ),
                            Container(
                              width: widget.width * 0.16,
                              height: 1,
                              color: Colors.white.withOpacity(0.15),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8557A).withOpacity(0.85),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'New',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// Background painter decorative stars matching image environment
class _SparkleBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFFFFB347).withOpacity(0.6);
    canvas.drawCircle(Offset(size.width * 0.15, size.height * 0.25), 1.2, paint);
    canvas.drawCircle(Offset(size.width * 0.22, size.height * 0.32), 0.8, paint);
    canvas.drawCircle(Offset(size.width * 0.82, size.height * 0.18), 1.5, paint);
    canvas.drawCircle(Offset(size.width * 0.88, size.height * 0.28), 1.0, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ─────────────────────────────────────────────────────────────────────────────
//  Chat list item (Normal Messages View)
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
                showKhatRequestModal(
                  context,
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
//  Premium Avatar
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
//  Pulsing presence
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
//  Unread badge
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