import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/constants/app_routes.dart';
import '../core/theme/theme.dart';
import '../core/theme/theme_extensions.dart';
import '../shared/widgets/buttons.dart';

/// Welcome / Front Page
/// Premium minimal design: brand text, tagline, single CTA
/// Calm, confident, luxury feel with strong whitespace
/// 
/// Modes:
/// 1. Interactive (default) - Shows button for new users
/// 2. Auto-pass (returning users) - No button, auto-navigates after 2 seconds
class WelcomeScreen extends StatefulWidget {
  final bool autoPass;

  const WelcomeScreen({
    super.key,
    this.autoPass = false,
  });

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late AnimationController _backgroundController;
  late Animation<double> _logoFadeAnimation;
  late Animation<double> _logoScaleAnimation;
  late Animation<double> _taglineFadeAnimation;
  late Animation<double> _buttonFadeAnimation;
  late Animation<double> _buttonTranslateAnimation;
  late Animation<double> _backgroundWarmthAnimation;

  @override
  void initState() {
    super.initState();
    
    // Premium motion discipline: slow, smooth, barely noticeable
    // Total duration: ~2200ms for calm, patient sequence (increased for more intentional timing)
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 2200),
      vsync: this,
    );

    // Logo animation: appears first, completes fully before others
    // Opacity: 0 → 1, Scale: 0.97 → 1.0, Duration: ~1200ms
    _logoFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOut), // Smooth, linear ease
      ),
    );

    _logoScaleAnimation = Tween<double>(begin: 0.97, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOut), // Smooth, linear ease
      ),
    );

    // Tagline animation: appears after clear pause
    // Opacity: 0 → 1 only, Delay: ~900ms after logo starts (+100ms), Duration: ~1000ms
    _taglineFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.41, 0.86, curve: Curves.easeOut), // Clear pause, then smooth fade (+~100ms delay)
      ),
    );

    // Button animation: appears last with longest delay
    // Opacity: 0 → 1, Vertical movement: max 4px upward, Delay: ~1300ms after logo (+100ms), Duration: ~1000ms
    _buttonFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.59, 1.0, curve: Curves.easeOut), // Longest delay, smooth fade (+~100ms delay)
      ),
    );

    _buttonTranslateAnimation = Tween<double>(begin: 4.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.59, 1.0, curve: Curves.easeOut), // Smooth, barely noticeable (+~100ms delay)
      ),
    );

    // Ambient color drift: very subtle continuous background warmth
    // Two extremely close blush tones from AMOR palette (2-3% difference max) for barely perceptible drift
    // Duration: 27 seconds for slow, atmospheric feel (25-30s range)
    _backgroundController = AnimationController(
      duration: const Duration(seconds: 27),
      vsync: this,
    );

    // Gentle ease in-out curve for smooth, natural motion
    // No noticeable start/stop, feels like breathing light - calm, warm, and premium
    _backgroundWarmthAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _backgroundController,
        curve: Curves.easeInOut, // Smooth, atmospheric motion
      ),
    );

    _animationController.forward();
    // Continuous reverse loop for seamless ambient drift
    _backgroundController.repeat(reverse: true);

    // ✅ AUTO-PASS FOR RETURNING USERS
    if (widget.autoPass) {
      Future.delayed(const Duration(seconds: 2), () {
        if (!mounted) return;
        Navigator.pushReplacementNamed(
          context,
          AppRoutes.home,
        );
      });
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _backgroundController.dispose();
    super.dispose();
  }

  void _navigateToVerification() {
    // ✅ FIX 2 CRITICAL: Using pushReplacementNamed instead of pushNamed
    // This removes WelcomeScreen from the navigation stack BEFORE OTP starts
    // Prevents iOS from jumping back during Firebase auth state refresh
    Navigator.pushReplacementNamed(context, AppRoutes.verification);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: AnimatedBuilder(
        animation: _backgroundWarmthAnimation,
        builder: (context, child) {
          // Ambient color drift: interpolate between two extremely close blush tones from AMOR palette
          // Colors derived directly from rosePink (F48FB1) blended with white for subtle warmth
          // Color 1: White with ~0.8% rosePink blend - RGB: 255, 254, 254
          // Color 2: White with ~1.1% rosePink blend - RGB: 255, 254, 253
          // Difference is ~2.5% (max 3%) for barely perceptible drift
          // Background reads as pure white at first glance, with subtle atmospheric warmth
          // No directional movement, no waves, no gradients sliding - just gentle color drift
          final ambientBlush = Color.lerp(
            context.colors.background,
            AppThemeKit.rosePink.withOpacity(
              Theme.of(context).brightness == Brightness.dark ? 0.18 : 0.06,
            ),
            0.04 + (_backgroundWarmthAnimation.value * 0.03),
          ) ?? context.colors.background;
          
          return Container(
            // Flat background color that drifts gently - no gradients, no directional movement
            // Ambient color drift creates barely perceptible sense of life
            // Like changing light - calm, warm, and premium
            color: ambientBlush,
            child: child,
          );
        },
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppThemeKit.spacingXL),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Spacer to position logo higher, establishing authority
                  const Spacer(flex: 3),
                  
                  // "amor" brand text - positioned higher for authority
                  AnimatedBuilder(
                    animation: _animationController,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: _logoScaleAnimation.value,
                        child: Opacity(
                          opacity: _logoFadeAnimation.value,
                          child: Text(
                            'amor',
                            style: AppThemeKit.headlineLarge(context).copyWith(
                              fontSize: 60,
                              fontWeight: FontWeight.w900,
                              color: AppThemeKit.rosePink,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                      );
                    },
                  ),

                  // Generous spacing from logo
                  const SizedBox(height: AppThemeKit.spacingXL * 2),

                  // Tagline: "Not about many. About one."
                  // Thin, warm gray tone, centered
                  AnimatedBuilder(
                    animation: _animationController,
                    builder: (context, child) {
                      return Opacity(
                        opacity: _taglineFadeAnimation.value,
                        child: Text(
                          'Not about many. About one.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w300,
                            height: 1.5,
                            letterSpacing: 0.3,
                            color: const Color(0xFF9A8A8A), // Warm gray with subtle pink hint to harmonize with brand
                          ),
                        ),
                      );
                    },
                  ),

                  // Increased spacing between tagline and button
                  const SizedBox(height: AppThemeKit.spacingXL * 4),

                  // Single "Get Started" button - positioned lower, feels invited
                  // ✅ HIDDEN FOR AUTO-PASS MODE (RETURNING USERS)
                  if (!widget.autoPass)
                    AnimatedBuilder(
                      animation: _animationController,
                      builder: (context, child) {
                        return Transform.translate(
                          offset: Offset(0, _buttonTranslateAnimation.value),
                          child: Opacity(
                            opacity: _buttonFadeAnimation.value,
                            child: PremiumCTAButton(
                              label: 'Get Started',
                              onPressed: _navigateToVerification,
                              expanded: true,
                            ),
                          ),
                        );
                      },
                    ),

                  // Increased spacer to move button lower, feels invited not pushed
                  const Spacer(flex: 4),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}