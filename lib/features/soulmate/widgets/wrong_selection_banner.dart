import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/theme.dart';
import '../../../core/constants/app_ui.dart';

/// Wrong Selection Banner
/// Shows for 2 seconds when user picks a NON-soulmate profile
/// Then automatically navigates back to Discover/Home
class WrongSelectionBanner extends StatefulWidget {
  const WrongSelectionBanner({
    super.key,
    required this.onComplete,
  });

  final VoidCallback onComplete;

  @override
  State<WrongSelectionBanner> createState() => _WrongSelectionBannerState();
}

class _WrongSelectionBannerState extends State<WrongSelectionBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  Timer? _autoCompleteTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    );
    _controller.forward();

    // Auto-complete after 2 seconds
    _autoCompleteTimer = Timer(const Duration(seconds: 2), () {
      _controller.reverse().then((_) {
        widget.onComplete();
      });
    });
  }

  @override
  void dispose() {
    _autoCompleteTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: Container(
        padding: const EdgeInsets.all(AppThemeKit.spacingMD),
        decoration: BoxDecoration(
          color: AppThemeKit.surface,
          borderRadius: BorderRadius.circular(AppUI.r28),
          border: Border.all(
            color: AppThemeKit.border,
            width: AppThemeKit.borderWidth,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.10),
              blurRadius: 32,
              offset: const Offset(0, 6),
              spreadRadius: 0,
            ),
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 16,
              offset: const Offset(0, 2),
              spreadRadius: 0,
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(
              Icons.favorite_outline_rounded,
              color: AppThemeKit.textSecondary,
              size: 24,
            ),
            const SizedBox(width: AppThemeKit.spacingMD),
            Expanded(
              child: Text(
                'Ohh you missed — don\'t worry, keep swiping to find your soulmate',
                style: AppThemeKit.bodyMedium.copyWith(
                  color: AppThemeKit.textPrimary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

