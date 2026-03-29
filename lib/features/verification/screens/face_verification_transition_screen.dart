import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/config/dev_flags.dart';
import '../../../core/theme/theme_extensions.dart';

class FaceVerificationTransitionScreen extends StatefulWidget {
  const FaceVerificationTransitionScreen({super.key});

  @override
  State<FaceVerificationTransitionScreen> createState() =>
      _FaceVerificationTransitionScreenState();
}

class _FaceVerificationTransitionScreenState
    extends State<FaceVerificationTransitionScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    
    // Initialize fade animation
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    ));
    
    // Start fade in animation
    _fadeController.forward();
    
    // TEMPORARY BYPASS: Skip face verification if DevFlags.disableFaceVerification is true
    Timer(const Duration(milliseconds: 1500), () {
      if (mounted) {
        if (DevFlags.disableFaceVerification) {
          // Navigate directly to interests screen
          Navigator.pushReplacementNamed(
            context,
            AppRoutes.interests,
          );
        } else {
          // Navigate to FaceVerificationScreen
          Navigator.pushReplacementNamed(
            context,
            AppRoutes.faceVerification,
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: Container(
        decoration: BoxDecoration(
          // Dark romantic gradient background
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF1A0F1A), // Dark base
              const Color(0xFF2D1B2D), // Deep purple
              const Color(0xFF1A0F1A), // Dark base
            ],
            stops: const [0.0, 0.5, 1.0],
          ),
        ),
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Center text: "You look amazing ✨\nNow let's verify you're real"
                  Text(
                    'You look amazing ✨\nNow let\'s verify you\'re real',
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                          fontSize: 32,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: -0.5,
                          height: 1.3,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  // Subtext: "This keeps AMOR safe & genuine"
                  Text(
                    'This keeps AMOR safe & genuine',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w400,
                          color: Colors.white.withValues(alpha: 0.7),
                          letterSpacing: 0.3,
                          height: 1.5,
                        ),
                    textAlign: TextAlign.center,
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

