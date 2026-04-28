import 'package:flutter/material.dart';

import '../../../../core/navigation/app_navigator.dart';
import '../../../../core/theme/theme_extensions.dart';
import '../../services/paywall_service.dart';

class PremiumPopup extends StatelessWidget {
  const PremiumPopup({
    super.key,
    this.title = 'AMOR Premium',
    this.subtitle,
    this.message = 'Upgrade to unlock premium features.',
    this.onUnlock,
  });

  final String title;
  final String? subtitle;
  final String message;
  final Future<void> Function()? onUnlock;

  static Future<void> show(
    BuildContext context, {
    String title = 'AMOR Premium',
    String message = 'Upgrade to unlock premium features.',
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => PremiumPopup(
        title: title,
        message: message,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: context.colors.surface,
      title: Text(
        title,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color: context.colors.textPrimary,
        ),
      ),
      content: Text(
        subtitle ?? message,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: context.colors.textSecondary,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => AppNavigator.pop(context),
          child: const Text('Not now'),
        ),
        FilledButton(
          onPressed: () async {
            AppNavigator.pop(context);
            if (onUnlock != null) {
              await onUnlock!.call();
              return;
            }
            await PaywallService.instance.showForLikes(context);
          },
          child: const Text('Upgrade'),
        ),
      ],
    );
  }
}
