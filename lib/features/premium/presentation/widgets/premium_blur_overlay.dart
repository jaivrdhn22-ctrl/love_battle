import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../core/theme/theme_extensions.dart';
import '../../services/paywall_service.dart';

class PremiumBlurOverlay extends StatelessWidget {
  const PremiumBlurOverlay({
    super.key,
    required this.child,
    this.message = 'Unlock with AMOR Premium',
  });

  final Widget child;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.12),
                child: Center(
                  child: ElevatedButton.icon(
                    onPressed: () => PaywallService.instance.showForLikes(context),
                    icon: const Icon(Icons.lock_rounded, size: 18),
                    label: Text(message),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      backgroundColor: context.colors.surface,
                      foregroundColor: context.colors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
