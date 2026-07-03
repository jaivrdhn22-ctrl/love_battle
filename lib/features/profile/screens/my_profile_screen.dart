import 'package:flutter/material.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/navigation/app_navigator.dart';
import '../../../core/navigation/app_transitions.dart';
import '../../../core/state/user_state.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../soulmate/screens/soulmate_guess_game_screen.dart';
import '../../soulmate/services/soulmate_guess_service.dart';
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
  late final Animation<double>  _fadeAnimation;
  late final Animation<Offset>  _slideAnimation;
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

  void _openSettings()   => AppNavigator.pushNamed(context, AppRoutes.settings);
  void _openMeUPlus()    => AppNavigator.pushNamed(context, AppRoutes.premiumPaywall);
  void _openExclusive()  => AppNavigator.pushNamed(context, AppRoutes.premiumPaywall);

  Future<void> _openSoulmateGame() async {
    final canPlay = await SoulmateGuessService().isEligible();
    if (!canPlay || !mounted) return;

    await AppNavigator.pushRoute(
      context,
      AppTransitions.fadeSlide(const SoulmateGuessGameScreen()),
    );
    await _soulmateCardKey.currentState?.refreshState();
  }

  @override
  Widget build(BuildContext context) {
    final mq   = MediaQuery.of(context);
    final hPad = mq.size.width < 360 ? 14.0 : 18.0;

    return Scaffold(
      // Solid adaptive base — prevents bleed-through in dark mode
      backgroundColor: context.colors.surface,
      body: Stack(
        children: [
          // ── Adaptive background ──────────────────────────────────────────
          const Positioned.fill(child: _Background()),

          // ── Entrance-animated content ────────────────────────────────────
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
                      userName:         _profile.name,
                      photoUrls:        _profile.photos,
                      fallbackImageUrl: _profile.primaryPhotoUrl,
                      onSettingsTap:    _openSettings,
                    ),

                    const SizedBox(height: 24),

                    // ── Action tiles ──
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: SoulmateStatusCard(
                            key:        _soulmateCardKey,
                            onPlayTap:  _openSoulmateGame,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(child: BoostProfileCard()),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // ── Premium section ──
                    PremiumSplitSection(
                      onMeUPlusTap:   _openMeUPlus,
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

// ── Adaptive background ────────────────────────────────────────────────────────
//
//  Light mode  →  clean white-to-near-white gradient + very faint brand orbs
//  Dark mode   →  deep cinematic surface gradient + same orbs at lower opacity
//
//  All colours derived from context.colors / AppThemeKit — zero hardcoding.
// ─────────────────────────────────────────────────────────────────────────────
class _Background extends StatelessWidget {
  const _Background();

  @override
  Widget build(BuildContext context) {
    final isDark   = Theme.of(context).brightness == Brightness.dark;
    final surface  = context.colors.surface;
    final primary  = context.colors.primary;

    // Gradient stops shift between light and dark modes.
    // Dark mode: fully opaque stops — semi-transparent values bleed through
    // and can wash out text colour (the "invisible name" bug).
    final gradientColors = isDark
        ? [
            surface, // solid, no opacity, no bleed-through
            surface,
            surface,
          ]
        : [
            surface,                       // pure surface (white in light)
            surface.withOpacity(0.98),
            surface.withOpacity(0.96),
          ];

    // Orb opacities — subtler in dark mode to avoid neon feel
    final primaryOrbOpacity   = isDark ? 0.035 : 0.055;
    final secondaryOrbOpacity = isDark ? 0.028 : 0.045;

    return Stack(
      children: [
        // ── Base gradient ──
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end:   Alignment.bottomCenter,
              colors: gradientColors,
            ),
          ),
        ),

        // ── Top-left primary bloom (rose / brand) ──
        Positioned(
          top:  -60,
          left: -40,
          child: _Orb(
            size:    220,
            color:   primary,
            opacity: primaryOrbOpacity,
            blur:    80,
          ),
        ),

        // ── Top-right lavender accent ──
        Positioned(
          top:   40,
          right: -60,
          child: _Orb(
            size:    180,
            // Use the app-wide lavender token if it exists in AppThemeKit;
            // fall back to a tinted mix of primary so dark-mode still looks right.
            color:   AppThemeKit.lavender,
            opacity: secondaryOrbOpacity,
            blur:    70,
          ),
        ),
      ],
    );
  }
}

// ── Orb helper ────────────────────────────────────────────────────────────────
class _Orb extends StatelessWidget {
  const _Orb({
    required this.size,
    required this.color,
    required this.opacity,
    required this.blur,
  });

  final double size;
  final Color  color;
  final double opacity;
  final double blur;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width:  size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          // withValues keeps the correct colour space across Flutter versions
          color: color.withOpacity(opacity),
          boxShadow: [
            BoxShadow(
              color:       color.withOpacity(opacity * 1.1),
              blurRadius:  blur,
              spreadRadius: blur * 0.12,
            ),
          ],
        ),
      ),
    );
  }
}
