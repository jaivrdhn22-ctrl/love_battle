import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart';

/// Brand Priming Page (2.5 seconds)
/// Center wordmark logo text → "amor" with subtle entrance animation
/// After 2.5 seconds → auto navigate to Welcome/Front page
class BrandPrimingScreen extends StatefulWidget {
  const BrandPrimingScreen({super.key});

  @override
  State<BrandPrimingScreen> createState() => _BrandPrimingScreenState();
}

class _BrandPrimingScreenState extends State<BrandPrimingScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<double> _translateAnimation;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    
    // Subtle entrance animation: fade, scale, and translate
    // Slow and gentle animation for premium feel
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1400),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOutCubic,
      ),
    );

    _scaleAnimation = Tween<double>(begin: 0.96, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOutCubic,
      ),
    );

    _translateAnimation = Tween<double>(begin: 8.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOutCubic,
      ),
    );

    // Play animation once on page load
    _animationController.forward();

    // Auto navigate after 2.5 seconds
    Future.delayed(const Duration(milliseconds: 2500), () {
      if (!_hasNavigated && mounted) {
        _hasNavigated = true;
        AppNavigator.pushReplacementNamed(context, AppRoutes.welcome);
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Spacer to position logo slightly above vertical center
          const Spacer(flex: 45),
          Center(
            child: AnimatedBuilder(
              animation: _animationController,
              builder: (context, child) {
                return Transform.translate(
                  offset: Offset(0, _translateAnimation.value),
                  child: Transform.scale(
                    scale: _scaleAnimation.value,
                    child: Opacity(
                      opacity: _fadeAnimation.value,
                      child: Text(
                        'amor',
                        style: AppThemeKit.headlineLarge(context).copyWith(
                          fontSize: 60,
                          fontWeight: FontWeight.w900,
                          color: AppThemeKit.rosePink,
                          letterSpacing: 1.2,
                          shadows: [
                            // Very subtle soft shadow/glow behind text
                            Shadow(
                              color: AppThemeKit.rosePink.withOpacity(0.08),
                              blurRadius: 12,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Spacer(flex: 55),
        ],
      ),
    );
  }
}

