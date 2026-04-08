import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/services/user_service.dart';

/// 2-second universe page after profile setup
/// "Opening your Amity universe…"
/// Soft fade → auto navigate to Home
class UniverseScreen extends StatefulWidget {
  const UniverseScreen({super.key});

  @override
  State<UniverseScreen> createState() => _UniverseScreenState();
}

class _UniverseScreenState extends State<UniverseScreen>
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

    // Navigate after 2 seconds with fade out to Home/Discover
    Future.delayed(const Duration(seconds: 2), () {
      if (!_hasNavigated && mounted) {
        _fadeController.reverse().then((_) async {
          if (!_hasNavigated && mounted) {
            // Get user gender for home screen
            final userService = UserService();
            final userData = await userService.getCurrentUserData();
            final gender = userData?['gender']?.toString() ?? 'female';

            _hasNavigated = true;
            AppNavigator.pushReplacementNamed(
              context,
              AppRoutes.home,
              arguments: gender,
            );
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
            child: Text(
              'Opening your campus universe…',
              textAlign: TextAlign.center,
              style: AppThemeKit.headlineMedium(context).copyWith(
                fontWeight: FontWeight.w600,
                color: AppThemeKit.lavender,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

