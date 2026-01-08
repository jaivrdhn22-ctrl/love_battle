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
          borderRadius: BorderRadius.circular(20),
          color: AppThemeKit.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              // Image with AspectRatio 3/4, but fill screen for full-screen card
              Positioned.fill(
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
              // Gradient overlay
              Positioned.fill(
                child: DecoratedBox(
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
                ),
              ),
              // Footer with name and year
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Name (weight 600)
                      Text(
                        profile.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: true,
                        style: AppThemeKit.headlineMedium.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      // Year only (weight 300)
                      if (profile.year.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          profile.year,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: true,
                          style: AppThemeKit.bodyMedium.copyWith(
                            color: Colors.white.withOpacity(0.9),
                            fontWeight: FontWeight.w300,
                          ),
                        ),
                      ],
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

