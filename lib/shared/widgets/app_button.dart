import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

enum AppButtonType { primary, outlined }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.type = AppButtonType.primary,
    this.expanded = true,
    this.pillShape = false,
    this.brighter = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonType type;
  final bool expanded;
  final bool pillShape;
  final bool brighter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderRadius = pillShape 
        ? BorderRadius.circular(999) 
        : BorderRadius.circular(16);
    
    final backgroundColor = brighter && type == AppButtonType.primary
        ? AppColors.primary.withValues(alpha: 1.0)
        : null;
    
    final child = switch (type) {
      AppButtonType.primary => ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: backgroundColor,
            shape: RoundedRectangleBorder(
              borderRadius: borderRadius,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
        ),
      AppButtonType.outlined => OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.primary, width: 1.5),
            shape: RoundedRectangleBorder(
              borderRadius: borderRadius,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
        ),
    };

    if (!expanded) return child;
    return SizedBox(width: double.infinity, child: child);
  }
}


