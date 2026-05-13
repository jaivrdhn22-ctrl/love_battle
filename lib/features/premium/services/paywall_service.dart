import 'package:flutter/material.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/navigation/app_navigator.dart';

class PaywallService {
  PaywallService._();
  static final PaywallService instance = PaywallService._();
  factory PaywallService() => instance;

  Future<void> showForLikes([BuildContext? context]) async {
    final resolvedContext = _resolveContext(context);
    if (resolvedContext == null) return;
    await AppNavigator.pushNamed(
      resolvedContext,
      AppRoutes.premiumPaywall,
      arguments: 'likes',
    );
  }
  Future<void> showRetryPaywall(BuildContext context) async {
    final resolvedContext = _resolveContext(context);
    if (resolvedContext == null) return;

    await AppNavigator.pushNamed(
      resolvedContext,
      AppRoutes.premiumPaywall,
      arguments: 'soulmate_retry',
    );
  }

  Future<void> showForSoulmate([BuildContext? context]) async {
    final resolvedContext = _resolveContext(context);
    if (resolvedContext == null) return;
    await AppNavigator.pushNamed(
      resolvedContext,
      AppRoutes.premiumPaywall,
      arguments: 'soulmate',
    );
  }

  Future<void> showForDirectMessage([BuildContext? context]) async {
    final resolvedContext = _resolveContext(context);
    if (resolvedContext == null) return;
    await AppNavigator.pushNamed(
      resolvedContext,
      AppRoutes.premiumPaywall,
      arguments: 'direct_message',
    );
  }

  Future<void> showForBoost([BuildContext? context]) async {
    final resolvedContext = _resolveContext(context);
    if (resolvedContext == null) return;

    await AppNavigator.pushNamed(
      resolvedContext,
      AppRoutes.premiumPaywall,
      arguments: 'boost',
    );
  }

  BuildContext? _resolveContext(BuildContext? context) {
    if (context != null) {
      return context;
    }
    return WidgetsBinding.instance.focusManager.primaryFocus?.context;
  }
}
