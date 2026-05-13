import 'package:flutter/material.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/navigation/app_navigator.dart';
import '../../../core/navigation/app_transitions.dart';
import '../../../core/state/user_state.dart';
import '../../soulmate/screens/soulmate_guess_game_screen.dart';
import '../models/profile_model.dart';
import '../widgets/boost_profile_card.dart';
import '../widgets/premium_split_section.dart';
import '../widgets/profile_identity_header.dart';
import '../widgets/soulmate_status_card.dart';

class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key});

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen>
    with SingleTickerProviderStateMixin {
  late AmityProfile _profile;
  late final AnimationController _entranceController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;
  final GlobalKey<SoulmateStatusCardState> _soulmateCardKey =
      GlobalKey<SoulmateStatusCardState>();

  @override
  void initState() {
    super.initState();
    _profile = userProfileNotifier.value;
    userProfileNotifier.addListener(_onProfileChanged);

    _entranceController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.018),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _entranceController, curve: Curves.easeOutCubic),
    );
    _entranceController.forward();
  }

  @override
  void dispose() {
    userProfileNotifier.removeListener(_onProfileChanged);
    _entranceController.dispose();
    super.dispose();
  }

  void _onProfileChanged() {
    if (!mounted) return;
    setState(() {
      _profile = userProfileNotifier.value;
    });
  }

  void _openSettings() {
    AppNavigator.pushNamed(context, AppRoutes.settings);
  }

  Future<void> _openSoulmateGame() async {
    await AppNavigator.pushRoute(
      context,
      AppTransitions.fadeSlide(const SoulmateGuessGameScreen()),
    );
    await _soulmateCardKey.currentState?.refreshState();
  }

  void _openMeUPlus() {
    AppNavigator.pushNamed(context, AppRoutes.premiumPaywall);
  }

  void _openExclusive() {
    AppNavigator.pushNamed(context, AppRoutes.premiumPaywall);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final mediaQuery = MediaQuery.of(context);
    final bottomSafe = mediaQuery.padding.bottom;
    final screenWidth = mediaQuery.size.width;
    final hPad = screenWidth < 360 ? 14.0 : 18.0;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: isDark
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF111020),
                    Color(0xFF17132C),
                    Color(0xFF0E0E1A),
                  ],
                )
              : const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFFFFFAFD),
                    Color(0xFFF8F2FF),
                    Color(0xFFF3F4FF),
                  ],
                ),
        ),
        child: Stack(
          children: [
            // ── Ambient orbs ──
            Positioned(
              top: -100,
              left: -60,
              child: IgnorePointer(
                child: _AmbientOrb(
                  size: 240,
                  color: const Color(0xFFFF9DC4),
                  opacity: isDark ? 0.09 : 0.11,
                  blurRadius: 80,
                  spreadRadius: 16,
                ),
              ),
            ),
            Positioned(
              top: 200,
              right: -80,
              child: IgnorePointer(
                child: _AmbientOrb(
                  size: 220,
                  color: const Color(0xFFCAB0FF),
                  opacity: isDark ? 0.08 : 0.09,
                  blurRadius: 80,
                  spreadRadius: 10,
                ),
              ),
            ),
            Positioned(
              bottom: 240,
              left: 20,
              child: IgnorePointer(
                child: _AmbientOrb(
                  size: 160,
                  color: const Color(0xFFFFD7A0),
                  opacity: isDark ? 0.06 : 0.07,
                  blurRadius: 60,
                  spreadRadius: 8,
                ),
              ),
            ),

            // ── Main content ──
            FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    hPad,
                    0,
                    hPad,
                    bottomSafe + 100,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ── Identity hero ──
                      ProfileIdentityHeader(
                        userName: _profile.name,
                        photoUrls: _profile.photos,
                        fallbackImageUrl: _profile.primaryPhotoUrl,
                        onSettingsTap: _openSettings,
                      ),

                      const SizedBox(height: 24),

                      // ── Action tiles ──
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final compact = constraints.maxWidth < 640;
                          if (compact) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SoulmateStatusCard(
                                  key: _soulmateCardKey,
                                  onPlayTap: _openSoulmateGame,
                                ),
                                const SizedBox(height: 12),
                                const BoostProfileCard(),
                              ],
                            );
                          }
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: SoulmateStatusCard(
                                  key: _soulmateCardKey,
                                  onPlayTap: _openSoulmateGame,
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(child: BoostProfileCard()),
                            ],
                          );
                        },
                      ),

                      const SizedBox(height: 12),

                      // ── Premium section ──
                      PremiumSplitSection(
                        onMeUPlusTap: _openMeUPlus,
                        onExclusiveTap: _openExclusive,
                      ),

                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Ambient orb helper ────────────────────────────────────────────────────────

class _AmbientOrb extends StatelessWidget {
  const _AmbientOrb({
    required this.size,
    required this.color,
    required this.opacity,
    required this.blurRadius,
    required this.spreadRadius,
  });

  final double size;
  final Color color;
  final double opacity;
  final double blurRadius;
  final double spreadRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: opacity),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: opacity * 1.2),
            blurRadius: blurRadius,
            spreadRadius: spreadRadius,
          ),
        ],
      ),
    );
  }
}