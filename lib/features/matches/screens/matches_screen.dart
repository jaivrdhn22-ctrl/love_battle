import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/navigation/app_navigator.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../shared/services/match_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/amor_loader.dart';
import '../../chats/screens/chat_detail_screen.dart';
import '../../profile/screens/full_profile_screen.dart';
import '../../connections/presentation/widgets/liked_you_section.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Design tokens — mirrors _DT in ChatsScreen for visual consistency
// ─────────────────────────────────────────────────────────────────────────────
class _DT {
  // Card (match list)
  static const double cardRadius = 22;
  static const double cardPad    = 18;
  static const double cardGap    = 18;

  // Animations
  static const Duration itemReveal  = Duration(milliseconds: 480);
  static const Duration itemStagger = Duration(milliseconds: 55);
}

// ─────────────────────────────────────────────────────────────────────────────
//  MatchesScreen
// ─────────────────────────────────────────────────────────────────────────────
class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key});

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  final MatchService _matchService = MatchService();
  final UserService  _userService  = UserService();

  /// Emits `true` when the current user has ≥ 1 incoming like.
  /// ⚠️  Adapt the subcollection name to match your Firestore schema:
  ///     common options: 'liked_by', 'likes', 'received_likes'
  Stream<bool> get _hasLikesStream {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      return Stream.value(false);
    }

    return FirebaseFirestore.instance
        .collection('likes')
        .where('toUid', isEqualTo: uid)
        .limit(1)
        .snapshots()
        .map((snapshot) => snapshot.docs.isNotEmpty);
    }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark     = brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Mirror ChatsScreen: light icons on dark, dark icons on light
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            // ── Atmospheric background — same depth as ChatsScreen ─────────
            _MatchesAtmosphericBackground(primary: context.colors.primary),

            // ── Content ───────────────────────────────────────────────────
            SafeArea(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppThemeKit.spacingMD,
                ),
                children: [
                  const SizedBox(height: 8),

                  // ── Likes section: visible ONLY when ≥ 1 like exists ─────
                  StreamBuilder<bool>(
                    stream: _hasLikesStream,
                    builder: (context, snap) {
                      if (snap.data != true) return const SizedBox.shrink();
                      return const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          LikedYouSection(),
                          SizedBox(height: 24),
                        ],
                      );
                    },
                  ),

                  // ── Matches StreamBuilder ─────────────────────────────────
                  StreamBuilder<List<Map<String, dynamic>>>(
                    stream: _matchService.getMatchedUsersWithTimestamp(),
                    builder: (context, snapshot) {
                      // Loading
                      if (snapshot.connectionState ==
                              ConnectionState.waiting &&
                          snapshot.data == null) {
                        return const Center(
                            child: AmorLoader(fullScreen: true));
                      }

                      // Error
                      if (snapshot.hasError) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              children: [
                                Text(
                                  'Error loading matches',
                                  style: AppThemeKit.bodyMedium(context)
                                      .copyWith(color: AppThemeKit.error),
                                ),
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: () => setState(() {}),
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      final matches = snapshot.data ?? [];

                      // ── Empty state ───────────────────────────────────────
                      if (matches.isEmpty) {
                        return _EmptyMatchesState(
                          onStartDiscovering: () => AppNavigator.pushNamed(
                            context,
                            AppRoutes.home,
                          ),
                        );
                      }

                      // ── Match cards ───────────────────────────────────────
                      return Column(
                        children: List.generate(matches.length, (index) {
                          final match      = matches[index];
                          final matchedUid = match['userId'] as String?;
                          if (matchedUid == null) {
                            return const SizedBox.shrink();
                          }

                          return Padding(
                            padding: EdgeInsets.only(
                              bottom:
                                  index < matches.length - 1 ? _DT.cardGap : 0,
                            ),
                            child: FutureBuilder<
                                DocumentSnapshot<Map<String, dynamic>>>(
                              future: FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(matchedUid)
                                  .get(),
                              builder: (context, userSnap) {
                                if (userSnap.connectionState ==
                                    ConnectionState.waiting) {
                                  return const SizedBox.shrink();
                                }
                                if (!userSnap.hasData ||
                                    !userSnap.data!.exists) {
                                  return const SizedBox.shrink();
                                }

                                final profile = _userService
                                    .documentToProfile(userSnap.data!);
                                if (profile == null) {
                                  return const SizedBox.shrink();
                                }

                                final avatarUrl =
                                    profile.primaryPhotoUrl.trim();

                                return _MatchCard(
                                  profile:   profile,
                                  avatarUrl: avatarUrl,
                                  userService: _userService,
                                );
                              },
                            ),
                          );
                        }),
                      );
                    },
                  ),

                  const SizedBox(height: 120),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Atmospheric background — mirrors ChatsScreen's _AtmosphericBackground
// ─────────────────────────────────────────────────────────────────────────────
class _MatchesAtmosphericBackground extends StatelessWidget {
  const _MatchesAtmosphericBackground({required this.primary});
  final Color primary;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Stack(
        children: [
          // Top-right warm bloom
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
                    primary.withOpacity(0.13),
                    primary.withOpacity(0.04),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),
          // Bottom-left accent
          Positioned(
            bottom: 220,
            left: -90,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    primary.withOpacity(0.06),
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
//  Match card — glassmorphic, mirrors ChatsScreen card quality
// ─────────────────────────────────────────────────────────────────────────────
class _MatchCard extends StatefulWidget {
  const _MatchCard({
    required this.profile,
    required this.avatarUrl,
    required this.userService,
  });

  final dynamic profile;
  final String  avatarUrl;
  final UserService userService;

  @override
  State<_MatchCard> createState() => _MatchCardState();
}

class _MatchCardState extends State<_MatchCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressCtrl;
  late final Animation<double>   _scaleAnim;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _pressCtrl, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile   = widget.profile;
    final avatarUrl = widget.avatarUrl;

    return AnimatedBuilder(
      animation: _scaleAnim,
      builder: (_, child) =>
          Transform.scale(scale: _scaleAnim.value, child: child),
      child: GestureDetector(
        onTapDown:   (_) => _pressCtrl.forward(),
        onTapCancel: ()  => _pressCtrl.reverse(),
        onTapUp: (_) {
          _pressCtrl.reverse();
          HapticFeedback.lightImpact();
          AppNavigator.pushNamed(
            context,
            AppRoutes.chatDetail,
            arguments: ChatDetailArgs(profile: profile),
          );
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_DT.cardRadius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: _DT.cardPad, vertical: _DT.cardPad),
              decoration: BoxDecoration(
                color: context.colors.surface.withOpacity(0.72),
                borderRadius: BorderRadius.circular(_DT.cardRadius),
                border: Border.all(
                  color: Colors.white.withOpacity(0.10),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: context.colors.textPrimary.withOpacity(0.05),
                    blurRadius: 32,
                    offset: const Offset(0, 16),
                  ),
                  BoxShadow(
                    color: context.colors.primary.withOpacity(0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Avatar — taps to full profile
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      AppNavigator.pushNamed(
                        context,
                        AppRoutes.profile,
                        arguments: FullProfileArgs(profile: profile),
                      );
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            context.colors.primary.withOpacity(0.55),
                            context.colors.primary.withOpacity(0.18),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      padding: const EdgeInsets.all(2.5),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: context.colors.surface,
                        ),
                        padding: const EdgeInsets.all(2),
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: context.colors.surface.withOpacity(0.6),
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
                                    size: 26,
                                    color: context.colors.textSecondary
                                        .withOpacity(0.5),
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 16),

                  // Name + branch/year
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          profile.name,
                          style: AppThemeKit.bodyMedium(context).copyWith(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: context.colors.textPrimary,
                            letterSpacing: -0.4,
                            height: 1.1,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${profile.branch} • ${profile.year}',
                          style: AppThemeKit.bodySmall(context).copyWith(
                            fontSize: 13,
                            color: context.colors.textSecondary
                                .withOpacity(0.65),
                            fontWeight: FontWeight.w400,
                            height: 1.3,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 12),

                  Icon(
                    Icons.chevron_right_rounded,
                    color: context.colors.textSecondary.withOpacity(0.45),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Premium empty state — theme-aware throughout
// ═════════════════════════════════════════════════════════════════════════════
class _EmptyMatchesState extends StatelessWidget {
  final VoidCallback onStartDiscovering;
  const _EmptyMatchesState({required this.onStartDiscovering});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.72,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Heart
            _HeartIllustration(),

            const SizedBox(height: 40),

            // Title
            Text(
              'No matches yet',
              textAlign: TextAlign.center,
              style: AppThemeKit.headlineSmall(context).copyWith(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: context.colors.textPrimary,
                letterSpacing: -0.6,
                height: 1.15,
              ),
            ),

            const SizedBox(height: 14),

            // Subtitle — line 1
            Text(
              'Good things take time.',
              textAlign: TextAlign.center,
              style: AppThemeKit.bodySmall(context).copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: context.colors.textSecondary.withOpacity(0.75),
                height: 1.55,
              ),
            ),
            // Subtitle — line 2
            Text(
              'Someone special might be one swipe away.',
              textAlign: TextAlign.center,
              style: AppThemeKit.bodySmall(context).copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: context.colors.textSecondary.withOpacity(0.75),
                height: 1.55,
              ),
            ),

            const SizedBox(height: 30),

            _SparkleDivider(),

            const SizedBox(height: 30),

            _DiscoverButton(onTap: onStartDiscovering),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Heart illustration — glow adapts to dark / light mode
// ─────────────────────────────────────────────────────────────────────────────
class _HeartIllustration extends StatelessWidget {
  const _HeartIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark  = Theme.of(context).brightness == Brightness.dark;
    final primary = context.colors.primary;

    // Light mode: very pale pink glow — dark mode: deeper, cinematic
    final glowInner = primary.withOpacity(isDark ? 0.22 : 0.18);
    final glowOuter = primary.withOpacity(isDark ? 0.08 : 0.05);

    return SizedBox(
      width: 130,
      height: 130,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Adaptive glow disc
          Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  glowInner,
                  glowOuter,
                  Colors.transparent,
                ],
                stops: const [0.0, 0.55, 1.0],
              ),
            ),
          ),

          // Outlined heart
          Icon(
            Icons.favorite_border_rounded,
            size: 50,
            color: primary.withOpacity(isDark ? 0.65 : 0.72),
          ),

          // Sparkle — top right
          Positioned(
            top: 16,
            right: 12,
            child: Icon(
              Icons.add,
              size: 15,
              color: primary.withOpacity(isDark ? 0.50 : 0.58),
            ),
          ),

          // Sparkle — mid left
          Positioned(
            left: 16,
            bottom: 42,
            child: Icon(
              Icons.add,
              size: 10,
              color: primary.withOpacity(isDark ? 0.35 : 0.42),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Sparkle divider — theme-aware colour
// ─────────────────────────────────────────────────────────────────────────────
class _SparkleDivider extends StatelessWidget {
  const _SparkleDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final dividerColor = context.colors.textSecondary.withOpacity(0.18);
    final sparkleColor = context.colors.primary.withOpacity(0.50);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 44),
      child: Row(
        children: [
          Expanded(child: Container(height: 0.75, color: dividerColor)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 12,
              color: sparkleColor,
            ),
          ),
          Expanded(child: Container(height: 0.75, color: dividerColor)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Outlined pill CTA — derives colours from context.colors.primary
//  Press: AnimatedScale + AnimatedOpacity + HapticFeedback (mirrors ChatsScreen)
// ─────────────────────────────────────────────────────────────────────────────
class _DiscoverButton extends StatefulWidget {
  final VoidCallback onTap;
  const _DiscoverButton({required this.onTap});

  @override
  State<_DiscoverButton> createState() => _DiscoverButtonState();
}

class _DiscoverButtonState extends State<_DiscoverButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final primary    = context.colors.primary;
    final isDark     = Theme.of(context).brightness == Brightness.dark;
    // In dark mode use a very faint surface tint; light mode stays white
    final bgColor    = isDark
        ? context.colors.surface.withOpacity(0.35)
        : context.colors.surface;
    final borderOpacity = isDark ? 0.40 : 0.48;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale:    _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 85),
        curve:    Curves.easeOut,
        child: AnimatedOpacity(
          opacity:  _pressed ? 0.68 : 1.0,
          duration: const Duration(milliseconds: 85),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: Container(
                width: 218,
                height: 52,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(
                    color: primary.withOpacity(borderOpacity),
                    width: 1.3,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 15,
                      color: primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Start Discovering',
                      style: AppThemeKit.bodyMedium(context).copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: primary,
                        letterSpacing: 0.1,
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