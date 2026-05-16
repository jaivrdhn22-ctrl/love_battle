/// RevenueCat entitlement snapshot for UI and Firebase sync.
///
/// Use [toFirebasePatch] when writing `/users/{uid}` — map `premiumExpiry`
/// to a Firestore [Timestamp] in the sync layer.
class SubscriptionStatus {
  const SubscriptionStatus({
    required this.isPremium,
    this.expiry,
    this.productId,
    this.willRenew = false,
    this.managementUrl,
    this.originalAppUserId,
  });

  const SubscriptionStatus.free()
      : isPremium = false,
        expiry = null,
        productId = null,
        willRenew = false,
        managementUrl = null,
        originalAppUserId = null;

  final bool isPremium;
  final DateTime? expiry;
  final String? productId;
  final bool willRenew;
  final String? managementUrl;
  final String? originalAppUserId;

  /// Fields aligned with [PremiumService.loadFromFirebase] (`isPremium`, `plan`,
  /// `premiumExpiry`). Convert [expiry] to [Timestamp] before writing.
  Map<String, dynamic> toFirebasePatch() {
    return <String, dynamic>{
      'isPremium': isPremium,
      'plan': isPremium ? 'monthly' : 'free',
      if (expiry != null) 'premiumExpiry': expiry,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SubscriptionStatus &&
          runtimeType == other.runtimeType &&
          isPremium == other.isPremium &&
          expiry == other.expiry &&
          productId == other.productId &&
          willRenew == other.willRenew &&
          managementUrl == other.managementUrl &&
          originalAppUserId == other.originalAppUserId;

  @override
  int get hashCode => Object.hash(
        isPremium,
        expiry,
        productId,
        willRenew,
        managementUrl,
        originalAppUserId,
      );
}
