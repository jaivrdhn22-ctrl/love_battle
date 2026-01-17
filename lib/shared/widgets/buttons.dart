import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/theme.dart';

/// Premium CTA Pill Button
/// Fully rounded (pill/stadium shape), font weight 600, soft shadow
/// On press: animate scale to 0.975 for 90ms → return to 1.0 (ease-out only, no bounce/ripple/glow)
class PremiumCTAButton extends StatefulWidget {
  const PremiumCTAButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.expanded = true,
    this.showGradient = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool expanded;
  final bool showGradient; // For main CTA only

  @override
  State<PremiumCTAButton> createState() => _PremiumCTAButtonState();
}

class _PremiumCTAButtonState extends State<PremiumCTAButton>
    with TickerProviderStateMixin {
  late AnimationController _pressController;
  late Animation<double> _scaleAnimation;
  late AnimationController _idleController;
  late Animation<double> _shadowOpacityAnimation;

  @override
  void initState() {
    super.initState();
    
    // Press interaction controller: scale down on tap
    _pressController = AnimationController(
      duration: const Duration(milliseconds: 90), // 90ms for premium press feel
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.975).animate(
      CurvedAnimation(parent: _pressController, curve: Curves.easeOut), // Ease-out only, no bounce
    );
    
    // Idle breathing animation controller: subtle shadow highlight
    // Total cycle: 14000ms (14 seconds) for calm, mature feel
    // 7 second pause → 1 second breathe → 6 second pause (approximately)
    _idleController = AnimationController(
      duration: const Duration(milliseconds: 14000), // 14 second cycle with long pauses
      vsync: this,
    );
    
    // Very subtle shadow opacity breathing: 0.05 → 0.07 → 0.05
    // Breathing happens in a small window (50%-57% of cycle = ~1 second)
    // Long pauses before and after (50% of cycle = 7 seconds) for calm, mature feel
    _shadowOpacityAnimation = Tween<double>(begin: 0.05, end: 0.07).animate(
      CurvedAnimation(
        parent: _idleController,
        curve: const Interval(
          0.50, // Start breathing after 50% of cycle (7 second pause)
          0.57, // End breathing at 57% of cycle (~1 second breath)
          curve: Curves.easeInOut, // Smooth, natural breathing curve
        ),
      ),
    );
    
    // Start idle animation with initial delay, then repeat
    // First pause: 7 seconds, then breathe in/out (~1s), then pause and repeat
    // Using reverse: true so it breathes in and out naturally
    Future.delayed(const Duration(milliseconds: 7000), () {
      if (mounted) {
        _idleController.repeat(reverse: true);
      }
    });
  }

  @override
  void dispose() {
    _pressController.dispose();
    _idleController.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    if (widget.onPressed != null) {
      _pressController.forward();
    }
  }

  void _handleTapUp(TapUpDetails details) {
    _pressController.reverse();
    // Very light haptic feedback for premium interaction feel
    HapticFeedback.lightImpact();
    widget.onPressed?.call();
  }

  void _handleTapCancel() {
    _pressController.reverse();
  }

  @override
  Widget build(BuildContext context) {
    // Premium pink shade: further reduced saturation for calm, confident presence
    // Not attention-seeking, feels heavy and confident
    final premiumPink = const Color(0xFFF18BA0); // Further desaturated for restraint
    
    final button = ScaleTransition(
      scale: _scaleAnimation,
      child: AnimatedBuilder(
        animation: _idleController,
        builder: (context, child) {
          return Container(
            decoration: BoxDecoration(
              gradient: widget.showGradient
                  ? LinearGradient(
                      colors: [
                        AppThemeKit.rosePink, // 60%
                        AppThemeKit.lavender, // 40%
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
              color: widget.showGradient ? null : premiumPink,
              borderRadius: BorderRadius.circular(28), // Subtly increased from pill for refinement
              boxShadow: [
                // Wider, softer, breathing shadow for subtle premium animation
                // Opacity animates very subtly between 0.05 and 0.07 for calm breathing effect
                BoxShadow(
                  color: premiumPink.withOpacity(_shadowOpacityAnimation.value),
                  blurRadius: 40, // Wider blur for softer feel
                  spreadRadius: 2, // Slight spread for wider presence
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTapDown: _handleTapDown,
                onTapUp: _handleTapUp,
                onTapCancel: _handleTapCancel,
                borderRadius: BorderRadius.circular(28),
                splashColor: Colors.transparent, // No ripple effect
                highlightColor: Colors.transparent, // No glow effect
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppThemeKit.spacingXL,
                    vertical: AppThemeKit.spacingSM + 2, // Slightly reduced height
                  ),
                  child: Center(
                    child: Text(
                      widget.label,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppThemeKit.onPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );

    if (widget.expanded) {
      return SizedBox(width: double.infinity, child: button);
    }
    return button;
  }
}

/// Secondary text button (Cancel / Back)
class SecondaryTextButton extends StatelessWidget {
  const SecondaryTextButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: AppThemeKit.textPrimary,
        padding: const EdgeInsets.symmetric(
          horizontal: AppThemeKit.spacingMD,
          vertical: AppThemeKit.spacingSM,
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
      ),
    );
  }
}

