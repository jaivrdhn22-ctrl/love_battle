import 'package:flutter/material.dart';
import '../../core/theme/theme.dart';

/// Premium CTA Pill Button
/// Fully rounded (pill/stadium shape), font weight 600, thin elevation
/// On press: animate scale to 0.97 for 120ms → return to 1.0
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
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 120),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.97).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    if (widget.onPressed != null) {
      _controller.forward();
    }
  }

  void _handleTapUp(TapUpDetails details) {
    _controller.reverse();
    widget.onPressed?.call();
  }

  void _handleTapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final button = ScaleTransition(
      scale: _scaleAnimation,
      child: Container(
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
          color: widget.showGradient ? null : AppThemeKit.rosePink,
          borderRadius: BorderRadius.circular(AppThemeKit.radiusPill),
          boxShadow: [
            BoxShadow(
              color: AppThemeKit.rosePink.withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTapDown: _handleTapDown,
            onTapUp: _handleTapUp,
            onTapCancel: _handleTapCancel,
            borderRadius: BorderRadius.circular(AppThemeKit.radiusPill),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppThemeKit.spacingXL,
                vertical: AppThemeKit.spacingMD,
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

