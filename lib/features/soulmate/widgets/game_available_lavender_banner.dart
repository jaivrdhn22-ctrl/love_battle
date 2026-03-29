import 'package:flutter/material.dart';
import '../../../core/theme/theme.dart';

/// Game Available Lavender Banner
/// Active lavender banner that appears when soulmate exists
/// Shows "Start Soulmate Game" premium option
class GameAvailableLavenderBanner extends StatelessWidget {
  const GameAvailableLavenderBanner({
    super.key,
    required this.onTap,
  });

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppThemeKit.radius20),
      child: Container(
        padding: const EdgeInsets.all(AppThemeKit.spacingMD),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppThemeKit.lavender, AppThemeKit.lavenderDark],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(AppThemeKit.radius20),
        ),
        child: Row(
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              color: AppThemeKit.onSecondary,
              size: 24,
            ),
            const SizedBox(width: AppThemeKit.spacingMD),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Start Soulmate Game',
                    style: AppThemeKit.headlineSmall(context).copyWith(
                      color: AppThemeKit.onSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap to play now',
                    style: AppThemeKit.bodySmall(context).copyWith(
                      color: AppThemeKit.onSecondary.withOpacity(0.9),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_rounded,
              color: AppThemeKit.onSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

