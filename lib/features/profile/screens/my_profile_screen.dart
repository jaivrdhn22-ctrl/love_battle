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
      duration: const Duration(milliseconds: 420),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.025),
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
    final mediaQuery = MediaQuery.of(context);
    final bottomSafe = mediaQuery.padding.bottom;
    final screenWidth = mediaQuery.size.width;
    final horizontalPadding = screenWidth < 360 ? 12.0 : 16.0;
    final sideCardGap = screenWidth < 380 ? 10.0 : 12.0;
    final cardGap = screenWidth < 380 ? 10.0 : 12.0;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: theme.brightness == Brightness.dark
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF12101F), Color(0xFF1A1530), Color(0xFF0F0F17)],
                )
              : const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFF8FC), Color(0xFFF7F0FF), Color(0xFFF2F4FF)],
                ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -120,
              left: -40,
              child: IgnorePointer(
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFF9DC4).withValues(alpha: 0.13),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF9DC4).withValues(alpha: 0.16),
                        blurRadius: 90,
                        spreadRadius: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 180,
              right: -70,
              child: IgnorePointer(
                child: Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFCAB0FF).withValues(alpha: 0.1),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFCAB0FF).withValues(alpha: 0.14),
                        blurRadius: 88,
                        spreadRadius: 12,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: SafeArea(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      4,
                      horizontalPadding,
                      bottomSafe + 92,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ProfileIdentityHeader(
                          userName: _profile.name,
                          photoUrls: _profile.photos,
                          fallbackImageUrl: _profile.primaryPhotoUrl,
                          onSettingsTap: _openSettings,
                        ),
                        const SizedBox(height: 20),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final compact = constraints.maxWidth < 720;
                            if (compact) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SoulmateStatusCard(
                                    key: _soulmateCardKey,
                                    onPlayTap: _openSoulmateGame,
                                  ),
                                  SizedBox(height: cardGap),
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
                                SizedBox(width: sideCardGap),
                                const Expanded(child: BoostProfileCard()),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        PremiumSplitSection(
                          onMeUPlusTap: _openMeUPlus,
                          onExclusiveTap: _openExclusive,
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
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
