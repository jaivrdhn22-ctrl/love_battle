import 'package:flutter/material.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart';

/// Brand Priming Page (2.5 seconds)
/// Center wordmark logo text → "amor" with slow cinematic shimmer effect
/// After 2.5 seconds → auto navigate to Welcome/Front page
class BrandPrimingScreen extends StatefulWidget {
  const BrandPrimingScreen({super.key});

  @override
  State<BrandPrimingScreen> createState() => _BrandPrimingScreenState();
}

class _BrandPrimingScreenState extends State<BrandPrimingScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _shimmerController;
  late Animation<double> _shimmerAnimation;

  @override
  void initState() {
    super.initState();
    
    // Slow cinematic shimmer effect
    _shimmerController = AnimationController(
      duration: const Duration(milliseconds: 2500),
      vsync: this,
    )..repeat(reverse: true);

    _shimmerAnimation = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(
        parent: _shimmerController,
        curve: Curves.easeInOut,
      ),
    );

    // Auto navigate after 2.5 seconds
    Future.delayed(const Duration(milliseconds: 2500), () {
      if (mounted) {
        Navigator.pushReplacementNamed(context, AppRoutes.welcome);
      }
    });
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppThemeKit.background,
      body: Center(
        child: AnimatedBuilder(
          animation: _shimmerAnimation,
          builder: (context, child) {
            return Opacity(
              opacity: 0.85 + (_shimmerAnimation.value * 0.15),
              child: Text(
                'amor',
                style: AppThemeKit.headlineLarge.copyWith(
                  fontWeight: FontWeight.w900,
                  color: AppThemeKit.rosePink,
                  letterSpacing: -1.2,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

