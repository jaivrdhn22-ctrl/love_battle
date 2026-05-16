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
      duration: const Duration(milliseconds: 520),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.014),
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
    setState(() => _profile = userProfileNotifier.value);
  }

  void _openSettings() => AppNavigator.pushNamed(context, AppRoutes.settings);

  Future<void> _openSoulmateGame() async {
    await AppNavigator.pushRoute(
      context,
      AppTransitions.fadeSlide(const SoulmateGuessGameScreen()),
    );
    await _soulmateCardKey.currentState?.refreshState();
  }

  void _openMeUPlus() =>
      AppNavigator.pushNamed(context, AppRoutes.premiumPaywall);

  void _openExclusive() =>
      AppNavigator.pushNamed(context, AppRoutes.premiumPaywall);

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final hPad = mq.size.width < 360 ? 14.0 : 18.0;

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFD),
      body: Stack(
        children: [
          // ── Clean white background with very subtle blush ──
          const Positioned.fill(child: _Background()),

          // ── Content ──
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
                  mq.padding.bottom + 100,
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

                    // ── Action tiles (side by side) ──
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: SoulmateStatusCard(
                            key: _soulmateCardKey,
                            onPlayTap: _openSoulmateGame,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: const BoostProfileCard(),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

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
    );
  }
}

// ── Clean white background ────────────────────────────────────────────────────

class _Background extends StatelessWidget {
  const _Background();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Base: pure white gradient
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFFFFFFF),
                Color(0xFFFCFBFF),
                Color(0xFFF9F8FF),
              ],
            ),
          ),
        ),

        // Very subtle top rose blush — almost invisible
        Positioned(
          top: -60,
          left: -40,
          child: _Orb(
            size: 220,
            color: const Color(0xFFFFADD4),
            opacity: 0.055,
            blur: 80,
          ),
        ),

        // Very subtle top-right lavender
        Positioned(
          top: 40,
          right: -60,
          child: _Orb(
            size: 180,
            color: const Color(0xFFBBA8FF),
            opacity: 0.045,
            blur: 70,
          ),
        ),
      ],
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb({
    required this.size,
    required this.color,
    required this.opacity,
    required this.blur,
  });

  final double size;
  final Color color;
  final double opacity;
  final double blur;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: opacity),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: opacity * 1.1),
              blurRadius: blur,
              spreadRadius: blur * 0.12,
            ),
          ],
        ),
      ),
    );
  }
}