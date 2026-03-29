import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/theme.dart';

/// Game Gateway Banner
/// Default visible on Track screen, navigates to Curiosity & Guess games
class GameGatewayBanner extends StatefulWidget {
  const GameGatewayBanner({
    super.key,
    required this.onTap,
  });

  final VoidCallback onTap;

  @override
  State<GameGatewayBanner> createState() => _GameGatewayBannerState();
}

class _GameGatewayBannerState extends State<GameGatewayBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(AppThemeKit.radius20),
        child: Container(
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
                Icons.games_rounded,
                color: AppThemeKit.rosePink,
                size: 24,
              ),
              const SizedBox(width: AppThemeKit.spacingMD),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Curiosity & Guess Games',
                      style: AppThemeKit.headlineSmall(context).copyWith(
                        color: AppThemeKit.rosePink,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Discover your soulmate through games',
                      style: AppThemeKit.bodySmall(context).copyWith(
                        color: AppThemeKit.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_rounded,
                color: AppThemeKit.rosePink,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Game Available Banner
/// Appears only when a game is available, remains for 2 seconds as highlight
/// Tap opens the existing game screen
/// Uses Lavender color (40% usage)
class GameAvailableBanner extends StatefulWidget {
  const GameAvailableBanner({
    super.key,
    required this.onTap,
    this.autoNavigateAfter,
    this.onAutoNavigate,
  });

  final VoidCallback onTap;
  final Duration? autoNavigateAfter;
  final VoidCallback? onAutoNavigate;

  @override
  State<GameAvailableBanner> createState() => _GameAvailableBannerState();
}

class _GameAvailableBannerState extends State<GameAvailableBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  Timer? _autoNavigateTimer;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );
    _fadeController.forward();

    if (widget.autoNavigateAfter != null && widget.onAutoNavigate != null) {
      _autoNavigateTimer = Timer(widget.autoNavigateAfter!, () {
        _fadeController.reverse().then((_) {
          widget.onAutoNavigate?.call();
        });
      });
    }
  }

  @override
  void dispose() {
    _autoNavigateTimer?.cancel();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: InkWell(
        onTap: widget.onTap,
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
                      'Soulmate Game Available.',
                      style: AppThemeKit.headlineSmall(context).copyWith(
                        color: AppThemeKit.onSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tap to play now',
                      style: AppThemeKit.bodySmall(context).copyWith(
                        color: AppThemeKit.onSecondary.withOpacity(0.9),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
      ),
    );
  }
}

/// Verified Amity Banner
/// Trust signal in onboarding and top of Discover
/// Copy: "Amity Verified • Real Names • Respectful."
class VerifiedAmityBanner extends StatefulWidget {
  const VerifiedAmityBanner({
    super.key,
  });

  @override
  State<VerifiedAmityBanner> createState() => _VerifiedAmityBannerState();
}

class _VerifiedAmityBannerState extends State<VerifiedAmityBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppThemeKit.spacingLG,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: AppThemeKit.rosePinkLight,
          borderRadius: BorderRadius.circular(AppThemeKit.radius20),
          border: Border.all(
            color: AppThemeKit.rosePink.withOpacity(0.2),
            width: AppThemeKit.borderWidth,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.verified_rounded,
              color: AppThemeKit.rosePink,
              size: 16,
            ),
            const SizedBox(width: AppThemeKit.spacingSM),
            Expanded(
              child: Text(
                'Amity Verified • Real Names • Respectful Community.',
                style: AppThemeKit.bodySmall(context).copyWith(
                  color: AppThemeKit.rosePink,
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Profile Menu Banner / Strip
/// Minimal information only
class ProfileMenuBanner extends StatefulWidget {
  const ProfileMenuBanner({
    super.key,
    required this.onTap,
  });

  final VoidCallback onTap;

  @override
  State<ProfileMenuBanner> createState() => _ProfileMenuBannerState();
}

class _ProfileMenuBannerState extends State<ProfileMenuBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(AppThemeKit.radius20),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppThemeKit.spacingMD,
            vertical: AppThemeKit.spacingSM,
          ),
          decoration: BoxDecoration(
            color: AppThemeKit.surface,
            borderRadius: BorderRadius.circular(AppThemeKit.radius20),
            border: Border.all(
              color: AppThemeKit.border,
              width: AppThemeKit.borderWidth,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.person_rounded,
                color: AppThemeKit.textSecondary,
                size: 18,
              ),
              const SizedBox(width: AppThemeKit.spacingSM),
              Text(
                'Profile',
                style: AppThemeKit.bodyMedium(context).copyWith(
                  color: AppThemeKit.textPrimary,
                ),
              ),
              const Spacer(),
              Icon(
                Icons.chevron_right_rounded,
                color: AppThemeKit.textSecondary,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

