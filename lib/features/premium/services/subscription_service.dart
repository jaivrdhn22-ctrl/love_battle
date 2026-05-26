import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../data/models/subscription_status.dart';
import 'monetization_analytics_service.dart';
import 'subscription_firebase_sync_service.dart';

/// RevenueCat-backed subscriptions. Keeps store state separate from
/// [PremiumService] until Firebase sync is wired.
class SubscriptionService {
  SubscriptionService._();
  static final SubscriptionService instance = SubscriptionService._();
  factory SubscriptionService() => instance;

  // ---------------------------------------------------------------------------
  // RevenueCat identifiers (must match RevenueCat dashboard)
  // ---------------------------------------------------------------------------
  //
  // Entitlement: "premium" — attached to the monthly product in Products.
  // Offering:    "default" — current offering identifier (RevenueCat default).
  // Package:     "monthly" — custom package id; falls back to $rc_monthly and
  //              [Offering.monthly] when the dashboard uses auto-generated ids.

  static const String entitlementId = 'meU+';
  static const String offeringId = 'default';
  static const String monthlyPackageId = 'monthly';

  /// RevenueCat auto-generated identifier when the Monthly package type is used.
  static const String revenueCatMonthlyPackageId = r'$rc_monthly';

  /// Package lookup order for [purchaseMonthly].
  static const List<String> _monthlyPackageIdCandidates = <String>[
    monthlyPackageId,
    revenueCatMonthlyPackageId,
  ];

  static String get revenueCatApiKey {
    if (Platform.isIOS) {
      return 'appl_mmzQfgpXEpSOVjoDOydWekGuHUr';
    } else if (Platform.isAndroid) {
      return 'goog_fLMrcdGvVoMqVUnUCgWpYqtMrJo';
    }
    throw UnsupportedError('Unsupported platform');
  }

  // ---------------------------------------------------------------------------
  // State
  // ---------------------------------------------------------------------------

  bool _isConfigured = false;
  bool _isInitializing = false;
  SubscriptionStatus _currentStatus = const SubscriptionStatus.free();
  Offerings? _cachedOfferings;
  CustomerInfo? _cachedCustomerInfo;

  final StreamController<SubscriptionStatus> _statusController =
      StreamController<SubscriptionStatus>.broadcast();

  void Function(CustomerInfo info)? _customerInfoListener;

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Whether RevenueCat reported an active `premium` entitlement.
  bool get isPremiumEntitled => _currentStatus.isPremium;

  /// Latest entitlement snapshot (store-side truth).
  SubscriptionStatus get currentStatus => _currentStatus;

  /// Emits whenever RevenueCat customer info changes (purchase, restore, renew).
  Stream<SubscriptionStatus> get statusStream => _statusController.stream;

  /// Last fetched offerings, if [fetchOfferings] succeeded.
  Offerings? get cachedOfferings => _cachedOfferings;

  /// Raw RevenueCat payload for advanced Firebase sync.
  CustomerInfo? get customerInfo => _cachedCustomerInfo;

  bool get isConfigured => _isConfigured;

  /// Configures RevenueCat on iOS/Android. Safe to call once at app start.
  ///
  /// Pass [appUserId] (e.g. Firebase UID) to alias purchases to the signed-in
  /// user. Omit on cold start before auth; call [identifyUser] after login.
  ///
  /// Prefer [initializeSafely] at app startup so a RevenueCat outage cannot
  /// block launch.
  Future<void> initialize({String? appUserId}) async {
    if (_isConfigured || _isInitializing) return;
    if (!_isMobileStore) {
      _log(LogLevel.info, 'Skipped — subscriptions unsupported on this platform');
      return;
    }

    _isInitializing = true;
    try {
      await Purchases.setLogLevel(kDebugMode ? LogLevel.debug : LogLevel.warn);
      await Purchases.setLogHandler(_handleRevenueCatLog);

      final configuration = PurchasesConfiguration(revenueCatApiKey)
        ..appUserID = _nonEmpty(appUserId);

      await Purchases.configure(configuration);
      _registerCustomerInfoListener();

      _isConfigured = true;
      _log(LogLevel.info, 'Configured (appUserId=${appUserId ?? 'anonymous'})');

      await refreshCustomerInfo();
      await _prefetchOfferingsForDebug();
    } catch (e, st) {
      _logError('initialize failed', e, st);
      rethrow;
    } finally {
      _isInitializing = false;
    }
  }

  /// App-start wrapper: logs and swallows errors so RevenueCat cannot crash boot.
  Future<void> initializeSafely({String? appUserId}) async {
    try {
      await initialize(appUserId: appUserId);
    } catch (e, st) {
      _logError('initializeSafely', e, st);
    }
  }

  /// Links the RevenueCat customer to [appUserId] after Firebase sign-in.
  Future<void> identifyUser(String appUserId) async {
    if (!_ensureConfigured()) return;

    final trimmed = appUserId.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(appUserId, 'appUserId', 'must not be empty');
    }

    try {
      final result = await Purchases.logIn(trimmed);
      await _applyCustomerInfo(result.customerInfo, source: 'logIn');
      _log(
        LogLevel.info,
        'Identified user (created=${result.created}, premium=$isPremiumEntitled)',
      );
    } catch (e, st) {
      _logError('identifyUser failed', e, st);
      rethrow;
    }
  }

  /// Post-login wrapper: never throws; no-ops when RevenueCat is unavailable.
  Future<void> identifyUserSafely(String appUserId) async {
    try {
      await identifyUser(appUserId);
    } catch (e, st) {
      _logError('identifyUserSafely', e, st);
    }
  }

  /// Resets to an anonymous RevenueCat user on sign-out.
  Future<void> logoutUser() async {
    if (!_isConfigured) return;

    try {
      final info = await Purchases.logOut();
      await _applyCustomerInfo(info, source: 'logOut');
      SubscriptionFirebaseSyncService.instance.clearCache();
      _cachedOfferings = null;
      _log(LogLevel.info, 'Logged out RevenueCat user');
    } catch (e, st) {
      _logError('logoutUser failed', e, st);
      rethrow;
    }
  }

  /// Sign-out wrapper: never throws; no-ops when RevenueCat is unavailable.
  Future<void> logoutUserSafely() async {
    try {
      await logoutUser();
    } catch (e, st) {
      _logError('logoutUserSafely', e, st);
    }
  }

  /// Fetches dashboard offerings and caches the result.
  Future<Offerings> fetchOfferings() async {
    if (!_ensureConfigured()) {
      throw StateError('SubscriptionService is not configured');
    }

    try {
      final offerings = await Purchases.getOfferings();
      _cachedOfferings = offerings;
      _logOfferingsResolution(offerings, source: 'fetchOfferings');
      _logRevenueCatCatalogDebug(offerings);
      return offerings;
    } catch (e, st) {
      _logError('fetchOfferings failed', e, st);
      rethrow;
    }
  }

  /// Purchases the `monthly` package from the `default` offering.
  Future<SubscriptionPurchaseResult> purchaseMonthly() async {
    if (!_ensureConfigured()) {
      return const SubscriptionPurchaseResult.failed(
        'Subscription service is not configured',
      );
    }

    try {
      _log(LogLevel.debug, 'purchaseMonthly: resolving monthly package…');
      final package = await _resolveMonthlyPackage();
      if (package == null) {
        _log(
          LogLevel.warn,
          'purchaseMonthly: aborted — no monthly package in offering '
          '"$offeringId" (see catalog debug above)',
        );
        return SubscriptionPurchaseResult.failed(
          'Monthly subscription is unavailable. '
          'Offering "$offeringId" has no "$monthlyPackageId" or '
          '"$revenueCatMonthlyPackageId" package.',
        );
      }

      _log(
        LogLevel.debug,
        'purchaseMonthly: purchasing package="${package.identifier}" '
        'product="${package.storeProduct.identifier}"',
      );

      MonetizationAnalyticsService.instance.logPurchaseStarted();

      final result = await Purchases.purchase(
        PurchaseParams.package(package),
      );
      await _applyCustomerInfo(result.customerInfo, source: 'purchase');
      _log(
        LogLevel.info,
        'purchaseMonthly: succeeded (premium=$isPremiumEntitled, '
        'product=${_currentStatus.productId})',
      );

      MonetizationAnalyticsService.instance.logPurchaseSuccess(
        productId: _currentStatus.productId,
      );

      return SubscriptionPurchaseResult.success(_currentStatus);
    } on PlatformException catch (e) {
      return _mapPurchasePlatformException(e);
    } catch (e, st) {
      MonetizationAnalyticsService.instance.clearPurchaseFlow();
      _logError('purchaseMonthly failed', e, st);
      return SubscriptionPurchaseResult.failed(e.toString());
    }
  }

  /// Restores previous App Store / Play Store purchases.
  Future<SubscriptionPurchaseResult> restorePurchases() async {
    if (!_ensureConfigured()) {
      return const SubscriptionPurchaseResult.failed(
        'Subscription service is not configured',
      );
    }

    try {
      MonetizationAnalyticsService.instance.logRestoreStarted();

      final info = await Purchases.restorePurchases();
      await _applyCustomerInfo(info, source: 'restore');
      _log(
        LogLevel.info,
        'Restore completed (premium=$isPremiumEntitled)',
      );

      if (!isPremiumEntitled) {
        MonetizationAnalyticsService.instance.clearRestoreFlow();
        return const SubscriptionPurchaseResult.failed(
          'No active premium subscription found to restore',
        );
      }

      MonetizationAnalyticsService.instance.logRestoreSuccess();

      return SubscriptionPurchaseResult.success(_currentStatus);
    } on PlatformException catch (e) {
      return _mapRestorePlatformException(e);
    } catch (e, st) {
      MonetizationAnalyticsService.instance.clearRestoreFlow();
      _logError('restorePurchases failed', e, st);
      return SubscriptionPurchaseResult.failed(e.toString());
    }
  }

  /// Refreshes customer info from RevenueCat (network).
  Future<SubscriptionStatus> refreshCustomerInfo() async {
    if (!_ensureConfigured()) return _currentStatus;

    try {
      _log(LogLevel.debug, 'refreshCustomerInfo: fetching from RevenueCat…');
      final info = await Purchases.getCustomerInfo();
      return await _applyCustomerInfo(info, source: 'refresh');
    } catch (e, st) {
      _logError('refreshCustomerInfo failed', e, st);
      rethrow;
    }
  }

  /// Removes RevenueCat listeners and clears cached store state.
  void dispose() {
    final listener = _customerInfoListener;
    if (listener != null) {
      Purchases.removeCustomerInfoUpdateListener(listener);
      _customerInfoListener = null;
    }

    _cachedOfferings = null;
    _cachedCustomerInfo = null;
    
  }

  // ---------------------------------------------------------------------------
  // Package resolution
  // ---------------------------------------------------------------------------

  Future<void> _prefetchOfferingsForDebug() async {
    if (!kDebugMode || !_isConfigured) return;
    try {
      await fetchOfferings();
    } catch (e, st) {
      _logError('prefetch offerings (debug)', e, st);
    }
  }

  Future<Package?> _resolveMonthlyPackage() async {
    Offerings offerings;
    try {
      offerings = _cachedOfferings ?? await fetchOfferings();
    } catch (e, st) {
      _logError('resolveMonthlyPackage: fetchOfferings failed', e, st);
      return null;
    }

    final offering = _resolveOffering(offerings);
    if (offering == null) {
      _log(
        LogLevel.warn,
        'resolveMonthlyPackage: no offering (configured="$offeringId", '
        'available=${offerings.all.keys.join(', ')})',
      );
      return null;
    }

    return _resolveMonthlyPackageFromOffering(offering);
  }

  /// Picks the configured offering, then [Offerings.current], then any offering
  /// that contains a monthly package.
  Offering? _resolveOffering(Offerings offerings) {
    final configured = offerings.getOffering(offeringId);
    if (configured != null) {
      _log(
        LogLevel.debug,
        'resolveOffering: using configured id="$offeringId"',
      );
      return configured;
    }

    final current = offerings.current;
    if (current != null) {
      _log(
        LogLevel.warn,
        'resolveOffering: "$offeringId" missing — falling back to '
        'current="${current.identifier}"',
      );
      return current;
    }

    for (final offering in offerings.all.values) {
      if (_resolveMonthlyPackageFromOffering(offering, logResolution: false) !=
          null) {
        _log(
          LogLevel.warn,
          'resolveOffering: "$offeringId" missing — falling back to '
          'offering="${offering.identifier}" (has monthly package)',
        );
        return offering;
      }
    }

    if (offerings.all.isNotEmpty) {
      final fallback = offerings.all.values.first;
      _log(
        LogLevel.warn,
        'resolveOffering: no monthly package in any offering — using first '
        'offering="${fallback.identifier}"',
      );
      return fallback;
    }

    return null;
  }

  Package? _resolveMonthlyPackageFromOffering(
    Offering offering, {
    bool logResolution = true,
  }) {
    for (final candidateId in _monthlyPackageIdCandidates) {
      final byId = offering.getPackage(candidateId);
      if (byId != null) {
        if (logResolution) {
          _log(
            LogLevel.debug,
            'resolvePackage: found via getPackage("$candidateId") in '
            'offering="${offering.identifier}"',
          );
        }
        return byId;
      }
    }

    final monthlySlot = offering.monthly;
    if (monthlySlot != null) {
      if (logResolution) {
        _log(
          LogLevel.debug,
          'resolvePackage: found via Offering.monthly '
          '(id="${monthlySlot.identifier}") in offering="${offering.identifier}"',
        );
      }
      return monthlySlot;
    }

    final byType = _firstPackageOfType(
      offering.availablePackages,
      PackageType.monthly,
    );
    if (byType != null) {
      if (logResolution) {
        _log(
          LogLevel.debug,
          'resolvePackage: found via PackageType.monthly '
          '(id="${byType.identifier}") in offering="${offering.identifier}"',
        );
      }
      return byType;
    }

    if (logResolution) {
      _log(
        LogLevel.warn,
        'resolvePackage: no monthly package in offering="${offering.identifier}" '
        '(packages=${_packageIdList(offering)})',
      );
    }
    return null;
  }

  Package? _firstPackageOfType(List<Package> packages, PackageType type) {
    for (final package in packages) {
      if (package.packageType == type) return package;
    }
    return null;
  }

  String _packageIdList(Offering offering) {
    if (offering.availablePackages.isEmpty) return '(none)';
    return offering.availablePackages
        .map((p) => '${p.identifier}(${p.packageType.name})')
        .join(', ');
  }

  // ---------------------------------------------------------------------------
  // Customer info → domain model
  // ---------------------------------------------------------------------------

  Future<SubscriptionStatus> _applyCustomerInfo(
    CustomerInfo info, {
    required String source,
  }) async {
    _cachedCustomerInfo = info;
    final next = _statusFromCustomerInfo(info);
    final changed = next != _currentStatus;

    _currentStatus = next;

    if (changed) {
      _log(
        LogLevel.info,
        'Status updated via $source (premium=${next.isPremium}, '
        'expiry=${next.expiry})',
      );
    }

    if (!_statusController.isClosed) {
      _statusController.add(next);
    }

    unawaited(
      SubscriptionFirebaseSyncService.instance.syncFromStatusSafely(next),
    );

    return next;
  }

  SubscriptionStatus _statusFromCustomerInfo(CustomerInfo info) {
    final entitlement = info.entitlements.all[entitlementId];
    final isActive = entitlement?.isActive ?? false;
    _logEntitlementResolution(info, entitlement, isActive);

    if (!isActive) {
      return SubscriptionStatus(
        isPremium: false,
        originalAppUserId: info.originalAppUserId,
        managementUrl: info.managementURL,
      );
    }

    return SubscriptionStatus(
      isPremium: true,
      expiry: _parseRevenueCatDate(entitlement?.expirationDate) ??
          _parseRevenueCatDate(info.latestExpirationDate),
      productId: entitlement?.productIdentifier,
      willRenew: entitlement?.willRenew ?? false,
      managementUrl: info.managementURL,
      originalAppUserId: info.originalAppUserId,
    );
  }

  DateTime? _parseRevenueCatDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  // ---------------------------------------------------------------------------
  // Listeners & logging
  // ---------------------------------------------------------------------------

  void _registerCustomerInfoListener() {
    _customerInfoListener ??= (info) {
      unawaited(_applyCustomerInfo(info, source: 'listener'));
    };
    Purchases.addCustomerInfoUpdateListener(_customerInfoListener!);
  }

  void _handleRevenueCatLog(LogLevel level, String message) {
    if (level == LogLevel.verbose && !kDebugMode) return;
    _log(level, message);
  }

  // ---------------------------------------------------------------------------
  // Temporary debug snapshots (debug builds only)
  // ---------------------------------------------------------------------------

  void _logRevenueCatCatalogDebug(Offerings offerings) {
    if (!kDebugMode) return;

    final offeringKeys = offerings.all.keys.toList()..sort();
    _log(
      LogLevel.debug,
      '[RC catalog] offerings (${offeringKeys.length}): $offeringKeys '
      '| current=${offerings.current?.identifier ?? '(none)'}',
    );

    for (final entry in offerings.all.entries) {
      final offering = entry.value;
      _log(
        LogLevel.debug,
        '[RC catalog] offering="${entry.key}" packages: '
        '${_packageIdList(offering)}',
      );
    }
  }

  void _logOfferingsResolution(Offerings offerings, {required String source}) {
    final count = offerings.all.length;
    final currentId = offerings.current?.identifier;
    final hasConfigured = offerings.getOffering(offeringId) != null;

    _log(
      LogLevel.info,
      'Offerings loaded via $source (count=$count, current=$currentId, '
      'configuredOffering=$offeringId present=$hasConfigured)',
    );

    if (count == 0) {
      _log(
        LogLevel.warn,
        'Offerings empty — check RevenueCat dashboard products/offerings',
      );
    } else if (!hasConfigured && currentId == null) {
      _log(
        LogLevel.warn,
        'Neither offering "$offeringId" nor a current offering is set',
      );
    }
  }

  void _logEntitlementResolution(
    CustomerInfo info,
    EntitlementInfo? entitlement,
    bool isActive,
  ) {
    if (!kDebugMode) return;

    final keys = info.entitlements.all.keys.toList()..sort();
    _log(
      LogLevel.debug,
      '[RC entitlements] configured="$entitlementId" active=$isActive '
      '| available (${keys.length}): $keys',
    );

    if (entitlement == null && keys.isNotEmpty) {
      _log(
        LogLevel.warn,
        '[RC entitlements] "$entitlementId" not in customer info — '
        'dashboard entitlement id may differ',
      );
    } else if (entitlement != null) {
      _log(
        LogLevel.debug,
        '[RC entitlements] "$entitlementId": '
        'product=${entitlement.productIdentifier}, '
        'willRenew=${entitlement.willRenew}, '
        'expires=${entitlement.expirationDate ?? '(none)'}',
      );
    } else if (keys.isEmpty) {
      _log(
        LogLevel.debug,
        '[RC entitlements] no entitlements on customer (free user or not yet synced)',
      );
    }
  }

  void _log(LogLevel level, String message) {
    if (!kDebugMode && level.index < LogLevel.warn.index) return;
    debugPrint('[SubscriptionService][$level] $message');
  }

  void _logError(String context, Object error, StackTrace stackTrace) {
    debugPrint('[SubscriptionService] $context: $error\n$stackTrace');
  }

  SubscriptionPurchaseResult _mapPurchasePlatformException(
    PlatformException exception,
  ) {
    final code = PurchasesErrorHelper.getErrorCode(exception);

    if (code == PurchasesErrorCode.purchaseCancelledError) {
      _log(LogLevel.info, 'Purchase cancelled by user');
      MonetizationAnalyticsService.instance.logPurchaseCancelled();
      return const SubscriptionPurchaseResult.cancelled();
    }

    MonetizationAnalyticsService.instance.clearPurchaseFlow();
    _log(LogLevel.warn, 'Purchase error ($code): ${exception.message}');
    return SubscriptionPurchaseResult.failed(
      exception.message ?? 'Purchase failed',
      errorCode: code,
    );
  }

  SubscriptionPurchaseResult _mapRestorePlatformException(
    PlatformException exception,
  ) {
    final code = PurchasesErrorHelper.getErrorCode(exception);

    if (code == PurchasesErrorCode.purchaseCancelledError) {
      MonetizationAnalyticsService.instance.clearRestoreFlow();
      return const SubscriptionPurchaseResult.cancelled();
    }

    MonetizationAnalyticsService.instance.clearRestoreFlow();
    _log(LogLevel.warn, 'Restore error ($code): ${exception.message}');
    return SubscriptionPurchaseResult.failed(
      exception.message ?? 'Restore failed',
      errorCode: code,
    );
  }

  bool _ensureConfigured() {
    if (_isConfigured) return true;
    _log(LogLevel.warn, 'Called before initialize()');
    return false;
  }

  bool get _isMobileStore {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android;
  }

  String? _nonEmpty(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

// ---------------------------------------------------------------------------
// Purchase results
// ---------------------------------------------------------------------------

sealed class SubscriptionPurchaseResult {
  const SubscriptionPurchaseResult();

  const factory SubscriptionPurchaseResult.success(
    SubscriptionStatus status,
  ) = SubscriptionPurchaseSuccess;

  const factory SubscriptionPurchaseResult.cancelled() =
      SubscriptionPurchaseCancelled;

  const factory SubscriptionPurchaseResult.failed(
    String message, {
    PurchasesErrorCode? errorCode,
  }) = SubscriptionPurchaseFailed;
}

final class SubscriptionPurchaseSuccess extends SubscriptionPurchaseResult {
  const SubscriptionPurchaseSuccess(this.status);
  final SubscriptionStatus status;
}

final class SubscriptionPurchaseCancelled extends SubscriptionPurchaseResult {
  const SubscriptionPurchaseCancelled();
}

final class SubscriptionPurchaseFailed extends SubscriptionPurchaseResult {
  const SubscriptionPurchaseFailed(this.message, {this.errorCode});
  final String message;
  final PurchasesErrorCode? errorCode;
}
