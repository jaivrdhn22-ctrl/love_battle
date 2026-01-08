import 'package:flutter/material.dart';
import '../../../core/theme/theme.dart';
import '../../../features/profile/models/profile_model.dart';
import '../../../core/constants/app_routes.dart';
import '../../../features/profile/screens/full_profile_screen.dart';

/// Success Selection Banner
/// Shows when user picks the REAL soulmate profile
/// Displays actions: View Profile, Like, Pass
class SuccessSelectionBanner extends StatelessWidget {
  const SuccessSelectionBanner({
    super.key,
    required this.profile,
    required this.onLike,
    required this.onPass,
  });

  final AmityProfile profile;
  final VoidCallback onLike;
  final VoidCallback onPass;

  void _handleViewProfile(BuildContext context) {
    Navigator.pushNamed(
      context,
      AppRoutes.profile,
      arguments: FullProfileArgs(profile: profile),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppThemeKit.spacingMD),
      decoration: BoxDecoration(
        color: AppThemeKit.lavenderLight,
        borderRadius: BorderRadius.circular(AppThemeKit.radius20),
        border: Border.all(
          color: AppThemeKit.lavender.withOpacity(0.3),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                color: AppThemeKit.lavender,
                size: 24,
              ),
              const SizedBox(width: AppThemeKit.spacingMD),
              Expanded(
                child: Text(
                  'You found someone special from your universe',
                  style: AppThemeKit.headlineSmall.copyWith(
                    color: AppThemeKit.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppThemeKit.spacingMD),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _handleViewProfile(context),
                  icon: const Icon(Icons.person_outline_rounded),
                  label: const Text('View Profile'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppThemeKit.lavender,
                    side: BorderSide(color: AppThemeKit.lavender),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppThemeKit.spacingMD,
                      vertical: AppThemeKit.spacingSM,
                    ),
                  ),
                ),
                FilledButton.icon(
                  onPressed: onLike,
                  icon: const Icon(Icons.favorite_rounded),
                  label: const Text('Like'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppThemeKit.lavender,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppThemeKit.spacingMD,
                      vertical: AppThemeKit.spacingSM,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: onPass,
                  icon: const Icon(Icons.close_rounded),
                  label: const Text('Pass'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppThemeKit.textSecondary,
                    side: BorderSide(color: AppThemeKit.textSecondary.withOpacity(0.3)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppThemeKit.spacingMD,
                      vertical: AppThemeKit.spacingSM,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

