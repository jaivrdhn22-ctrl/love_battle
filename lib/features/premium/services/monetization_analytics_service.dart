import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

/// Firebase Analytics for premium / monetization flows only.
///
/// All calls are fire-and-forget, swallow errors, and avoid PII in parameters.
class MonetizationAnalyticsService {
  MonetizationAnalyticsService._();
  static final MonetizationAnalyticsService instance =
      MonetizationAnalyticsService._();
  factory MonetizationAnalyticsService() => instance;

  static const String eventPaywallOpened = 'paywall_opened';
  static const String eventPurchaseStarted = 'purchase_started';
  static const String eventPurchaseCancelled = 'purchase_cancelled';
  static const String eventPurchaseSuccess = 'purchase_success';
  static const String eventRestoreStarted = 'restore_started';
  static const String eventRestoreSuccess = 'restore_success';
  static const String eventPremiumFeatureUsed = 'premium_feature_used';

  static const String paramSource = 'source';
  static const String paramFeature = 'feature';

  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  bool _purchaseFlowActive = false;
  bool _restoreFlowActive = false;

  void logPaywallOpened({String? source}) {
    unawaited(
      _logEvent(
        eventPaywallOpened,
        parameters: _params(source: source ?? 'unknown'),
      ),
    );
  }

  /// Returns false when a purchase flow is already in flight (dedupes UI retries).
  bool logPurchaseStarted({String? source}) {
    if (_purchaseFlowActive) return false;
    _purchaseFlowActive = true;
    unawaited(
      _logEvent(
        eventPurchaseStarted,
        parameters: _params(source: source),
      ),
    );
    return true;
  }

  void logPurchaseCancelled({String? source}) {
    if (!_purchaseFlowActive) return;
    _purchaseFlowActive = false;
    unawaited(
      _logEvent(
        eventPurchaseCancelled,
        parameters: _params(source: source),
      ),
    );
  }

  void logPurchaseSuccess({String? source, String? productId}) {
    if (!_purchaseFlowActive) return;
    _purchaseFlowActive = false;
    unawaited(
      _logEvent(
        eventPurchaseSuccess,
        parameters: _params(
          source: source,
          extra: productId == null ? null : {'product_id': _sanitize(productId)},
        ),
      ),
    );
  }

  void clearPurchaseFlow() {
    _purchaseFlowActive = false;
  }

  /// Returns false when a restore flow is already in flight.
  bool logRestoreStarted({String? source}) {
    if (_restoreFlowActive) return false;
    _restoreFlowActive = true;
    unawaited(
      _logEvent(
        eventRestoreStarted,
        parameters: _params(source: source),
      ),
    );
    return true;
  }

  void logRestoreSuccess({String? source}) {
    if (!_restoreFlowActive) return;
    _restoreFlowActive = false;
    unawaited(
      _logEvent(
        eventRestoreSuccess,
        parameters: _params(source: source),
      ),
    );
  }

  void clearRestoreFlow() {
    _restoreFlowActive = false;
  }

  void logPremiumFeatureUsed(String feature) {
    final sanitized = _sanitize(feature);
    if (sanitized.isEmpty) return;
    unawaited(
      _logEvent(
        eventPremiumFeatureUsed,
        parameters: {paramFeature: sanitized},
      ),
    );
  }

  Future<void> _logEvent(
    String name, {
    Map<String, Object>? parameters,
  }) async {
    try {
      await _analytics.logEvent(name: name, parameters: parameters);
      if (kDebugMode) {
        debugPrint(
          '[MonetizationAnalytics] $name'
          '${parameters == null ? '' : ' $parameters'}',
        );
      }
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[MonetizationAnalytics] $name failed: $e\n$st');
      }
    }
  }

  Map<String, Object>? _params({
    String? source,
    Map<String, Object>? extra,
  }) {
    final map = <String, Object>{};
    if (source != null) {
      final s = _sanitize(source);
      if (s.isNotEmpty) map[paramSource] = s;
    }
    if (extra != null) {
      for (final entry in extra.entries) {
        final v = entry.value;
        if (v is String) {
          final s = _sanitize(v);
          if (s.isNotEmpty) map[entry.key] = s;
        } else {
          map[entry.key] = v;
        }
      }
    }
    return map.isEmpty ? null : map;
  }

  /// Firebase param values: letters, numbers, underscores; max 100 chars.
  String _sanitize(String raw) {
    final trimmed = raw.trim().toLowerCase();
    if (trimmed.isEmpty) return '';
    final buffer = StringBuffer();
    for (final codeUnit in trimmed.codeUnits) {
      final c = String.fromCharCode(codeUnit);
      if ((codeUnit >= 48 && codeUnit <= 57) ||
          (codeUnit >= 97 && codeUnit <= 122) ||
          c == '_') {
        buffer.write(c);
      } else if (c == '-' || c == ' ') {
        buffer.write('_');
      }
    }
    final result = buffer.toString();
    if (result.length <= 100) return result;
    return result.substring(0, 100);
  }
}
