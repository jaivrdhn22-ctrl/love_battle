import 'package:flutter/material.dart';
import '../../../core/theme/theme.dart';

/// Game Reassurance Banner
/// Shows when no game is available
/// Light-pink reassurance message
class GameReassuranceBanner extends StatelessWidget {
  const GameReassuranceBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppThemeKit.spacingMD),
      decoration: BoxDecoration(
        color: AppThemeKit.rosePinkLight,
        borderRadius: BorderRadius.circular(AppThemeKit.radius20),
        border: Border.all(
          color: AppThemeKit.rosePink.withOpacity(0.3),
          width: AppThemeKit.borderWidth,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.favorite_outline_rounded,
            color: AppThemeKit.rosePink,
            size: 20,
          ),
          const SizedBox(width: AppThemeKit.spacingMD),
          Expanded(
            child: Text(
              'New campus universe game unlocked for you.',
              style: AppThemeKit.bodyMedium(context).copyWith(
                color: AppThemeKit.rosePink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

