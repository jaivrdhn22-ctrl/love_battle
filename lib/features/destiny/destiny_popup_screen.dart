import 'package:flutter/material.dart';
import 'dart:ui';
import '../../core/constants/app_routes.dart';
import '../../core/enums/compatibility_tier.dart';
import '../../core/theme/theme.dart';
import '../../shared/widgets/app_button.dart';
import 'destiny_queue_service.dart';

/// Destiny Popup Screen
/// 
/// Full-screen cinematic destiny popup that appears occasionally
/// based on compatibility tier.
/// 
/// Design:
/// - Uses SAME app gradient/pink/luxury theme
/// - Soft blur background of current screen
/// - Glow/romantic effect in theme colors only
/// - Rounded premium card in center
/// - NO black/dark cinematic style
class DestinyPopupScreen extends StatefulWidget {
  const DestinyPopupScreen({
    super.key,
    required this.tier,
    required this.profileId,
  });

  final CompatibilityTier tier;
  final String profileId;

  @override
  State<DestinyPopupScreen> createState() => _DestinyPopupScreenState();
}

class _DestinyPopupScreenState extends State<DestinyPopupScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<double> _glowAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
    ));

    _scaleAnimation = Tween<double>(
      begin: 0.85,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: const Interval(0.0, 0.8, curve: Curves.easeOutCubic),
    ));

    _glowAnimation = Tween<double>(
      begin: 0.3,
      end: 0.6,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    ));

    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  String _getTitle() {
    switch (widget.tier) {
      case CompatibilityTier.soulmate:
        return '❤️ A rare soulmate detected';
      case CompatibilityTier.madeForYou:
        return '💫 Someone made for you appeared';
      case CompatibilityTier.strongSpark:
        return '✨ A strong spark nearby';
      default:
        return '✨ A special connection';
    }
  }

  void _handleReveal() async {
    // Mark profile as played in Firebase
    final destinyQueueService = DestinyQueueService();
    await destinyQueueService.markPlayed(widget.profileId);
    
    // All tiers (Strong Spark, Made For You, Soulmate) open the same soulmate game
    // Close popup first, then navigate to game with profileId
    if (mounted) {
      Navigator.of(context).pop();
      Navigator.pushNamed(
        context,
        AppRoutes.soulmateGuessGame,
        arguments: widget.profileId, // Pass profileId to game screen
      );
    }
  }

  void _handleClose() async {
    // Mark profile as missed in Firebase
    final destinyQueueService = DestinyQueueService();
    await destinyQueueService.markMissed(widget.profileId, widget.tier);
    
    // Close popup
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        _handleClose();
        return true;
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Stack(
          children: [
            // Soft blur background with app theme gradient
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFFFFF9F9), // Luxury white
                      const Color(0xFFFDEFF3), // Very soft pink
                      const Color(0xFFF3E5F5), // Soft lavender
                    ],
                    stops: const [0.0, 0.5, 1.0],
                  ),
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                  child: Container(
                    color: Colors.white.withOpacity(0.3),
                  ),
                ),
              ),
            ),

            // Floating light blobs for depth (theme colors only)
            AnimatedBuilder(
              animation: _glowAnimation,
              builder: (context, child) {
                return Stack(
                  children: [
                    Positioned(
                      top: -50,
                      right: -50,
                      width: 200,
                      height: 200,
                      child: Opacity(
                        opacity: _glowAnimation.value,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                AppThemeKit.rosePink.withOpacity(0.2),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: -80,
                      left: -80,
                      width: 250,
                      height: 250,
                      child: Opacity(
                        opacity: _glowAnimation.value,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                AppThemeKit.lavender.withOpacity(0.15),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),

            // Premium card in center
            Center(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 32),
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: AppThemeKit.rosePink.withOpacity(0.15),
                          blurRadius: 30,
                          spreadRadius: 5,
                        ),
                        BoxShadow(
                          color: AppThemeKit.lavender.withOpacity(0.1),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Title
                        Text(
                          _getTitle(),
                          textAlign: TextAlign.center,
                          style: AppThemeKit.headlineMedium.copyWith(
                            color: AppThemeKit.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Subtext
                        Text(
                          'Not everyone gets this moment',
                          textAlign: TextAlign.center,
                          style: AppThemeKit.bodyMedium.copyWith(
                            color: AppThemeKit.textSecondary,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 32),

                        // Reveal button
                        AppButton(
                          label: 'Reveal',
                          onPressed: _handleReveal,
                          type: AppButtonType.primary,
                        ),
                        const SizedBox(height: 12),
                        
                        // Close button (optional - user can also tap outside if barrierDismissible is true)
                        TextButton(
                          onPressed: _handleClose,
                          child: Text(
                            'Maybe later',
                            style: AppThemeKit.bodyMedium.copyWith(
                              color: AppThemeKit.textSecondary,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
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

