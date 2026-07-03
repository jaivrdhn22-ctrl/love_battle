import 'package:flutter/material.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/constants/app_ui.dart';

/// Minimalist, clean fallback prompt card
class PromptCard extends StatelessWidget {
  final String question;
  final String answer;

  const PromptCard({
    super.key,
    required this.question,
    required this.answer,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 26),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: context.colors.textPrimary.withValues(alpha: 0.04),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(
          color: context.colors.textPrimary.withValues(alpha: 0.06),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            question,
            style: AppThemeKit.bodySmall(context).copyWith(
              color: context.colors.textSecondary,
              fontWeight: FontWeight.w600,
              fontSize: 14,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            answer,
            style: AppThemeKit.headlineSmall(context).copyWith(
              color: context.colors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 19,
              height: 1.4,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Luxury editorial discovery prompt card
/// Eliminates loud gradients to let serif typography stand out effortlessly
class PremiumPromptCard extends StatelessWidget {
  final String question;
  final String answer;

  const PremiumPromptCard({
    super.key,
    required this.question,
    required this.answer,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        // Pure quiet luxury: subtle dark/light surface with a high-end structural glow
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(AppUI.r28),
        border: Border.all(
          color: AppThemeKit.rosePink.withValues(alpha: isDark ? 0.16 : 0.24),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppThemeKit.rosePink.withValues(alpha: isDark ? 0.02 : 0.04),
            blurRadius: 32,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: context.colors.textPrimary.withValues(alpha: 0.03),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Elegant naked layout text layout replacing the bulky capsule wrapper
          Text(
            question,
            style: AppThemeKit.bodySmall(context).copyWith(
              color: AppThemeKit.rosePink,
              fontWeight: FontWeight.w700,
              fontSize: 13,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            answer,
            style: AppThemeKit.headlineMedium(context).copyWith(
              color: context.colors.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 22,
              height: 1.45,
              letterSpacing: -0.4,
            ),
          ),
        ],
      ),
    );
  }
}