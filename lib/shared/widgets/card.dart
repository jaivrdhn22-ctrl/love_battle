import 'package:flutter/material.dart';
import '../../core/theme/theme.dart';
import '../../features/profile/models/profile_model.dart';

/// Premium Profile Card
/// Rounded radius 20, Photo dominant (75% of card), Text block below: Name + Year only
/// No floating sparkles, random circles, or decorative glows
class PremiumProfileCard extends StatelessWidget {
  const PremiumProfileCard({
    super.key,
    required this.profile,
    this.onTap,
  });

  final AmityProfile profile;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: screenWidth,
        height: screenHeight,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppThemeKit.radius20),
          color: AppThemeKit.surface,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppThemeKit.radius20),
          child: Stack(
            children: [
              // Photo dominant area (75% of card)
              Positioned.fill(
                child: FractionallySizedBox(
                  heightFactor: 0.75,
                  child: Image.network(
                    profile.primaryPhotoUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: AppThemeKit.surfaceVariant,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.person_rounded,
                        size: 64,
                        color: AppThemeKit.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
              // Text block below image (25% of card)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: screenHeight * 0.25,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withOpacity(0.7),
                      ],
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(
                    AppThemeKit.spacingMD,
                    AppThemeKit.spacingLG,
                    AppThemeKit.spacingMD,
                    AppThemeKit.spacingMD,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      // Name only (weight 600)
                      Text(
                        profile.name,
                        style: AppThemeKit.headlineMedium.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Year only (weight 300)
                      if (profile.year.isNotEmpty)
                        Text(
                          profile.year,
                          style: AppThemeKit.bodyMedium.copyWith(
                            color: Colors.white.withOpacity(0.9),
                            fontWeight: FontWeight.w300,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

