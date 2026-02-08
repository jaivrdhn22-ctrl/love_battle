import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

/// Premium AMOR Heart Loader
/// 
/// A luxury animated outline heart loader with fast premium pulse animation.
/// Replaces default CircularProgressIndicator across the entire app.
/// 
/// Features:
/// - Outline heart icon (Icons.favorite_border) with premium feel
/// - Fast breathing scale animation (0.9 → 1.15 → 0.9)
/// - Subtle pink glow effect
/// - Optional text below
/// 
/// Usage:
/// ```dart
/// const AmorLoader()
/// 
/// // With text
/// AmorLoader(showText: true)
/// 
/// // Full screen loading
/// AmorLoader(showText: true, fullScreen: true)
/// ```
class AmorLoader extends StatefulWidget {
  const AmorLoader({
    super.key,
    this.showText = false,
    this.fullScreen = false,
    this.size,
    this.color,
  });

  /// Show "Loading AMOR..." text below the heart
  final bool showText;

  /// Full screen loading state with premium message
  final bool fullScreen;

  /// Size of the heart icon (default: 34, fullScreen: 54)
  final double? size;

  /// Custom color (defaults to AppColors.primary)
  final Color? color;

  @override
  State<AmorLoader> createState() => _AmorLoaderState();
}

class _AmorLoaderState extends State<AmorLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    
    // Fast premium animation: 700ms duration
    _controller = AnimationController(
      duration: const Duration(milliseconds: 700),
      vsync: this,
    );

    // Scale animation: 0.9 → 1.15 (fast luxury pulse)
    _scaleAnimation = Tween<double>(
      begin: 0.9,
      end: 1.15,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeInOut,
      ),
    );

    // Start animation loop (reverse creates 0.9 → 1.15 → 0.9 cycle)
    _controller.repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final heartColor = widget.color ?? AppColors.primary;
    final heartSize = widget.size ?? (widget.fullScreen ? 54.0 : 34.0);
    
    final heartWidget = AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          children: [
            // Subtle glow effect behind heart
            Container(
              width: heartSize,
              height: heartSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: heartColor.withOpacity(0.15),
                    blurRadius: 18,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
            // Animated outline heart
            ScaleTransition(
              scale: _scaleAnimation,
              child: Icon(
                Icons.favorite_border,
                color: heartColor,
                size: heartSize,
              ),
            ),
          ],
        );
      },
    );

    // Full screen loading state
    if (widget.fullScreen) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            heartWidget,
            const SizedBox(height: 14),
            Text(
              'Preparing something beautiful...',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade500,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    // With optional text
    if (widget.showText) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          heartWidget,
          const SizedBox(height: 12),
          Text(
            'Loading AMOR...',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      );
    }

    // Default: just the heart
    return Center(child: heartWidget);
  }
}

