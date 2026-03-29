import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/theme/theme_extensions.dart';

/// Pure UI-only boot screen shown during app startup
/// No navigation logic, no Firebase, no auth checks
class BootShellScreen extends StatelessWidget {
  const BootShellScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // AMOR app name text
            Text(
              'AMOR',
              style: TextStyle(
                fontSize: 42,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
                letterSpacing: 1.2,
              ),
            ),
            // No spinner - pure branded boot screen
          ],
        ),
      ),
    );
  }
}

