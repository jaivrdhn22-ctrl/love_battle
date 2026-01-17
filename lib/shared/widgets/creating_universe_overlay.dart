import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text.dart';
import '../../core/constants/app_ui.dart';

/// UI-only cinematic polish. Does not affect soulmate logic or navigation.
/// 
/// Enhanced with:
/// - Subtle text shimmer on "Creating your universe"
/// - Animated dots below text
/// - Single light haptic feedback at ~300-400ms
/// 
/// Timing preserved: ~3.5s total (400ms fade in + 3100ms hold + 400ms fade out)
class CreatingUniverseOverlay extends StatefulWidget {
  const CreatingUniverseOverlay({super.key});

  @override
  State<CreatingUniverseOverlay> createState() => _CreatingUniverseOverlayState();
}

class _CreatingUniverseOverlayState extends State<CreatingUniverseOverlay>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  
  late AnimationController _shimmerController;
  late Animation<double> _shimmerAnimation;
  
  late AnimationController _dotsController;
  
  bool _hasTriggeredHaptic = false;
  bool _isFadingOut = false;

  @override
  void initState() {
    super.initState();
    
    // Fade controller for overlay visibility
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    ));

    // Shimmer controller - slow, subtle movement (2.5-3s loop)
    _shimmerController = AnimationController(
      duration: const Duration(milliseconds: 2750),
      vsync: this,
    );
    _shimmerAnimation = Tween<double>(
      begin: -1.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _shimmerController,
      curve: Curves.easeInOut,
    ));

    // Dots controller for sequential animation
    _dotsController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    // Trigger haptic feedback at ~350ms after overlay appears
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted && !_hasTriggeredHaptic) {
        _hasTriggeredHaptic = true;
        HapticFeedback.lightImpact();
      }
    });

    // Start fade in
    _fadeController.forward().then((_) {
      // Start shimmer and dots animations
      _shimmerController.repeat();
      _dotsController.repeat();
      
      // Hold for ~3.1 seconds fully visible (400ms fade in + 3100ms hold + 400ms fade out ≈ 3.5s total display)
      Future.delayed(const Duration(milliseconds: 3100), () {
        if (mounted) {
          // Stop shimmer and dots before fade out
          setState(() {
            _isFadingOut = true;
          });
          _shimmerController.stop();
          _dotsController.stop();
          
          // Fade out
          _fadeController.reverse();
        }
      });
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _shimmerController.dispose();
    _dotsController.dispose();
    super.dispose();
  }

  // Helper to get dot opacity based on animation position (sequential fade)
  double _getDotOpacity(int dotIndex) {
    if (_isFadingOut) return 0.0;
    
    final progress = _dotsController.value;
    // Each dot gets 1/3 of the animation cycle
    final dotStart = dotIndex * (1.0 / 3.0);
    final dotEnd = (dotIndex + 1) * (1.0 / 3.0);
    
    if (progress >= dotStart && progress <= dotEnd) {
      // Fade in/out within dot's time window
      final localProgress = (progress - dotStart) / (dotEnd - dotStart);
      if (localProgress < 0.5) {
        // Fade in (0 -> 1)
        return localProgress * 2.0;
      } else {
        // Fade out (1 -> 0)
        return 2.0 * (1.0 - localProgress);
      }
    }
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return FadeTransition(
      opacity: _fadeAnimation,
      child: Container(
        color: AppColors.background,
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Main text with subtle shimmer (only when visible and not fading)
                AnimatedBuilder(
                  animation: Listenable.merge([_shimmerAnimation, _fadeAnimation]),
                  builder: (context, child) {
                    final currentlyVisible = _fadeAnimation.value > 0.99 && !_isFadingOut;
                    
                    if (!currentlyVisible) {
                      // No shimmer during fade-out
                      return Text(
                        'Creating your universe',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                          fontSize: 24,
                          letterSpacing: -0.3,
                        ),
                        textAlign: TextAlign.center,
                      );
                    }
                    
                    // Shimmer effect using ShaderMask
                    return ShaderMask(
                      shaderCallback: (bounds) {
                        // Very subtle shimmer - low contrast gradient
                        final shimmerProgress = _shimmerAnimation.value;
                        final shimmerWidth = bounds.width * 0.4;
                        final shimmerPosition = bounds.width * (shimmerProgress * 0.3 + 0.35);
                        
                        return ui.Gradient.linear(
                          Offset(shimmerPosition - shimmerWidth / 2, 0),
                          Offset(shimmerPosition + shimmerWidth / 2, 0),
                          [
                            AppColors.textPrimary.withValues(alpha: 1.0),
                            AppColors.textPrimary.withValues(alpha: 0.92),
                            AppColors.textPrimary.withValues(alpha: 1.0),
                          ],
                          [0.0, 0.5, 1.0],
                        );
                      },
                      blendMode: BlendMode.srcATop,
                      child: Text(
                        'Creating your universe',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                          fontSize: 24,
                          letterSpacing: -0.3,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    );
                  },
                ),
                
                // Animated dots
                const SizedBox(height: AppUI.sm),
                AnimatedBuilder(
                  animation: _dotsController,
                  builder: (context, child) {
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(3, (index) {
                        return Opacity(
                          opacity: _getDotOpacity(index),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3.0),
                            child: Text(
                              '•',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w400,
                                color: AppColors.textSecondary,
                                fontSize: 20,
                              ),
                            ),
                          ),
                        );
                      }),
                    );
                  },
                ),
                
                const SizedBox(height: AppUI.md),
                Text(
                  AppText.appName,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                    letterSpacing: 0.5,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

