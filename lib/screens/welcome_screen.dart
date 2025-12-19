import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_routes.dart';
import '../core/constants/app_text.dart';
import '../core/constants/app_ui.dart';
import '../shared/widgets/app_button.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with TickerProviderStateMixin {
  late AnimationController _shimmerController;
  late Animation<double> _shimmerAnimation;
  late AnimationController _exitController;
  late Animation<double> _exitAnimation;

  @override
  void initState() {
    super.initState();

    _shimmerController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat(reverse: true);

    _shimmerAnimation = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(
        parent: _shimmerController,
        curve: Curves.easeInOut,
      ),
    );

    _exitController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );

    _exitAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _exitController,
        curve: Curves.easeInOut,
      ),
    );
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  void _navigateToVerification() async {
    await _exitController.forward();
    if (mounted) {
      Navigator.pushNamed(context, AppRoutes.verification);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.primaryLight,
                    AppColors.secondaryLight,
                    AppColors.background,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: -120,
            right: -120,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 8),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            bottom: -140,
            left: -140,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                color: theme.colorScheme.secondary.withValues(alpha: 6),
                shape: BoxShape.circle,
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: AppUI.lg),
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(minHeight: constraints.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: 48),
                        AnimatedBuilder(
                          animation: _exitAnimation,
                          builder: (context, child) {
                            return Transform.translate(
                              offset: Offset(0, -50 * _exitAnimation.value),
                              child: Opacity(
                                opacity:
                                    1.0 - (_exitAnimation.value * 0.3),
                                child: Container(
                                  width: 120,
                                  height: 120,
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.primary
                                        .withValues(alpha: 12),
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: 3),
                                        blurRadius: 11,
                                        offset: const Offset(0, 5),
                                      ),
                                      BoxShadow(
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: 2.5),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    Icons.favorite_rounded,
                                    size: 64,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 32),
                        AnimatedBuilder(
                          animation: Listenable.merge(
                              [_shimmerAnimation, _exitAnimation]),
                          builder: (context, child) {
                            return Transform.translate(
                              offset: Offset(0, -50 * _exitAnimation.value),
                              child: Opacity(
                                opacity: (0.85 +
                                        (_shimmerAnimation.value * 0.15)) *
                                    (1.0 -
                                        (_exitAnimation.value * 0.3)),
                                child: Text(
                                  AppText.appName.toLowerCase(),
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.displayLarge
                                      ?.copyWith(
                                    fontWeight: FontWeight.w900,
                                    color: theme.colorScheme.primary,
                                    letterSpacing: -1.2,
                                    shadows: [
                                      Shadow(
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: 10),
                                        offset: const Offset(0, 2),
                                        blurRadius: 6,
                                      ),
                                      Shadow(
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: 5),
                                        offset: const Offset(0, 1),
                                        blurRadius: 3,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        Text(
                          AppText.welcomeTagline,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color:
                                theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppText.welcomeSubtitle,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color:
                                theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 48),
                        AppButton(
                          label: AppText.getStarted,
                          onPressed: _navigateToVerification,
                          pillShape: true,
                          brighter: true,
                        ),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
