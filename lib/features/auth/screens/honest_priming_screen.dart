import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart';

/// 2-second honest priming page before questionnaire
/// "12 Questions – Please answer honestly to find your soulmate."
class HonestPrimingScreen extends StatefulWidget {
  const HonestPrimingScreen({super.key});

  @override
  State<HonestPrimingScreen> createState() => _HonestPrimingScreenState();
}

class _HonestPrimingScreenState extends State<HonestPrimingScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );
    _fadeController.forward();

    // Navigate after 2 seconds with fade out
    Future.delayed(const Duration(seconds: 2), () {
      if (!_hasNavigated && mounted) {
        _fadeController.reverse().then((_) {
          if (!_hasNavigated && mounted) {
            _hasNavigated = true;
            AppNavigator.pushReplacementNamed(context, AppRoutes.soulmateQuestions);
          }
        });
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
      backgroundColor: Colors.transparent,
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppThemeKit.spacingXL),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Progress bar
                Container(
                  width: 200,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppThemeKit.surfaceVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.0, // 0% progress at start
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppThemeKit.lavender,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppThemeKit.spacingXL),
                // Title text
                Text(
                  '12 Questions – Please answer honestly to find your soulmate.',
                  textAlign: TextAlign.center,
                  style: AppThemeKit.headlineMedium(context).copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppThemeKit.rosePink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

