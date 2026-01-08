import 'package:flutter/material.dart';
import '../core/constants/app_routes.dart';
import '../core/theme/theme.dart';
import '../shared/widgets/buttons.dart';
import '../shared/widgets/banners.dart';

/// Welcome / Front Page
/// Hero image block 45–50% height
/// Wordmark "amor" centered
/// Trust strip at top: "Amity Verified • Real Names • Respectful Community."
/// Primary CTA: pill stadium button with rose 60% + lavender 40% only on CTA border/focus
/// Remove emoji tips and dramatic glows
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  void _navigateToVerification() {
    Navigator.pushNamed(context, AppRoutes.verification);
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: AppThemeKit.background,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Trust strip at top
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppThemeKit.spacingMD,
                  AppThemeKit.spacingMD,
                  AppThemeKit.spacingMD,
                  AppThemeKit.spacingSM,
                ),
                child: const VerifiedAmityBanner(),
              ),

              // Hero image block 45–50% height
              Container(
                height: screenHeight * 0.45,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppThemeKit.rosePinkLight,
                      AppThemeKit.lavenderLight,
                    ],
                  ),
                ),
                child: Center(
                  child: Text(
                    'amor',
                    style: AppThemeKit.headlineLarge.copyWith(
                      fontWeight: FontWeight.w900,
                      color: AppThemeKit.rosePink,
                      letterSpacing: -1.2,
                    ),
                  ),
                ),
              ),

              // Content section
              Padding(
                padding: const EdgeInsets.all(AppThemeKit.spacingXL),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Wordmark "amor" centered (if not already in hero)
                    const SizedBox(height: AppThemeKit.spacingLG),

                    // Tagline
                    Text(
                      'Designed exclusively for verified campus students — compatibility through science and play.',
                      textAlign: TextAlign.center,
                      style: AppThemeKit.bodyMedium.copyWith(
                        color: AppThemeKit.textSecondary,
                        fontWeight: FontWeight.w400,
                      ),
                    ),

                    const SizedBox(height: AppThemeKit.spacingXL),

                    // Primary CTA: pill stadium button
                    // Rose 60% + lavender 40% only on CTA border/focus
                    PremiumCTAButton(
                      label: 'Get Started',
                      onPressed: _navigateToVerification,
                      expanded: true,
                      showGradient: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
