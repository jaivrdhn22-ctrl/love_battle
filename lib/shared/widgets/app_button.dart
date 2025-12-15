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
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonType type;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final child = switch (type) {
      AppButtonType.primary => ElevatedButton(
          onPressed: onPressed,
          child: Text(label),
        ),
      AppButtonType.outlined => OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.primary, width: 1.5),
          ),
          child: Text(label),
        ),
    };

    if (!expanded) return child;
    return SizedBox(width: double.infinity, child: child);
  }
}


