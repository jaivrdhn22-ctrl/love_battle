import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../data/models/subscription_status.dart';
import 'premium_service.dart';

/// Syncs RevenueCat [SubscriptionStatus] to `/users/{uid}` premium fields only.
///
/// Writes `isPremium`, `plan`, and `premiumExpiry` with merge. Skips redundant
/// writes when Firestore already matches the intended patch.
class SubscriptionFirebaseSyncService {
  SubscriptionFirebaseSyncService._();
  static final SubscriptionFirebaseSyncService instance =
      SubscriptionFirebaseSyncService._();

  static const String fieldIsPremium = 'isPremium';
  static const String fieldPlan = 'plan';
  static const String fieldPremiumExpiry = 'premiumExpiry';

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? _lastSyncedUid;
  _PremiumFieldSnapshot? _lastSynced;

  /// Clears in-memory dedupe state (e.g. after sign-out).
  void clearCache() {
    _lastSyncedUid = null;
    _lastSynced = null;
  }

  /// Syncs [status] for the signed-in Firebase user. Never throws.
  Future<void> syncFromStatusSafely(SubscriptionStatus status) async {
    try {
      await syncFromStatus(status);
    } catch (e, st) {
      _logError('syncFromStatusSafely', e, st);
    }
  }

  /// Syncs [status] for the signed-in Firebase user.
  ///
  /// Returns `true` when a Firestore write was performed.
  Future<bool> syncFromStatus(SubscriptionStatus status) async {
    final uid = FirebaseAuth.instance.currentUser?.uid.trim();
    if (uid == null || uid.isEmpty) return false;
    return syncForUser(uid: uid, status: status);
  }

  /// Syncs [status] to `/users/{uid}`. Never throws.
  Future<void> syncForUserSafely({
    required String uid,
    required SubscriptionStatus status,
  }) async {
    try {
      await syncForUser(uid: uid, status: status);
    } catch (e, st) {
      _logError('syncForUserSafely', e, st);
    }
  }

  /// Syncs [status] to `/users/{uid}`.
  ///
  /// Returns `true` when a Firestore write was performed.
  Future<bool> syncForUser({
    required String uid,
    required SubscriptionStatus status,
  }) async {
    final trimmedUid = uid.trim();
    if (trimmedUid.isEmpty) return false;

    if (_lastSyncedUid != trimmedUid) {
      _lastSyncedUid = trimmedUid;
      _lastSynced = null;
    }

    final patch = buildFirestorePatch(status);

    if (await _shouldSkipWrite(trimmedUid, patch)) {
      return false;
    }

    await _firestore
        .collection('users')
        .doc(trimmedUid)
        .set(patch, SetOptions(merge: true));

    _rememberSynced(trimmedUid, patch);

    if (FirebaseAuth.instance.currentUser?.uid == trimmedUid) {
      await PremiumService.instance.loadFromFirebase();
    }

    if (kDebugMode) {
      debugPrint(
        '[SubscriptionFirebaseSync] synced uid=$trimmedUid '
        'isPremium=${patch[fieldIsPremium]} plan=${patch[fieldPlan]}',
      );
    }

    return true;
  }

  /// Premium-only patch with Firestore-safe types.
  @visibleForTesting
  Map<String, dynamic> buildFirestorePatch(SubscriptionStatus status) {
    return <String, dynamic>{
      fieldIsPremium: status.isPremium,
      fieldPlan: status.isPremium ? 'monthly' : 'free',
      fieldPremiumExpiry: status.isPremium
          ? dateTimeToFirestoreTimestamp(status.expiry)
          : null,
    };
  }

  /// Converts [dateTime] to UTC [Timestamp], or `null` when absent/invalid.
  @visibleForTesting
  static Timestamp? dateTimeToFirestoreTimestamp(DateTime? dateTime) {
    if (dateTime == null) return null;
    try {
      return Timestamp.fromDate(dateTime.toUtc());
    } catch (e, st) {
      debugPrint(
        '[SubscriptionFirebaseSync] invalid expiry DateTime: $dateTime\n$st',
      );
      return null;
    }
  }

  Future<bool> _shouldSkipWrite(
    String uid,
    Map<String, dynamic> patch,
  ) async {
    final cached = _lastSynced;
    if (cached != null && cached.matchesPatch(patch)) {
      return true;
    }

    final remote = await _readRemotePremiumFields(uid);
    if (remote != null && remote.matchesPatch(patch)) {
      _rememberSynced(uid, patch);
      return true;
    }

    return false;
  }

  Future<_PremiumFieldSnapshot?> _readRemotePremiumFields(String uid) async {
    try {
      final snapshot =
          await _firestore.collection('users').doc(uid).get();
      final data = snapshot.data();
      if (data == null) return null;
      return _PremiumFieldSnapshot.fromFirestore(data);
    } catch (e, st) {
      _logError('readRemotePremiumFields', e, st);
      return null;
    }
  }

  void _rememberSynced(String uid, Map<String, dynamic> patch) {
    _lastSyncedUid = uid;
    _lastSynced = _PremiumFieldSnapshot.fromPatch(patch);
  }

  void _logError(String context, Object error, StackTrace stackTrace) {
    debugPrint('[SubscriptionFirebaseSync] $context: $error\n$stackTrace');
  }
}

class _PremiumFieldSnapshot {
  const _PremiumFieldSnapshot({
    required this.isPremium,
    required this.plan,
    this.expiryUtcMs,
  });

  final bool isPremium;
  final String plan;
  final int? expiryUtcMs;

  factory _PremiumFieldSnapshot.fromPatch(Map<String, dynamic> patch) {
    return _PremiumFieldSnapshot(
      isPremium: patch[SubscriptionFirebaseSyncService.fieldIsPremium] == true,
      plan: (patch[SubscriptionFirebaseSyncService.fieldPlan] as String?) ??
          'free',
      expiryUtcMs: _expiryUtcMsFromPatch(
        patch[SubscriptionFirebaseSyncService.fieldPremiumExpiry],
      ),
    );
  }

  factory _PremiumFieldSnapshot.fromFirestore(Map<String, dynamic> data) {
    return _PremiumFieldSnapshot(
      isPremium: data[SubscriptionFirebaseSyncService.fieldIsPremium] == true,
      plan:
          (data[SubscriptionFirebaseSyncService.fieldPlan] as String?) ??
              'free',
      expiryUtcMs: _expiryUtcMsFromFirestore(
        data[SubscriptionFirebaseSyncService.fieldPremiumExpiry],
      ),
    );
  }

  bool matchesPatch(Map<String, dynamic> patch) {
    return matches(_PremiumFieldSnapshot.fromPatch(patch));
  }

  bool matches(_PremiumFieldSnapshot other) {
    if (isPremium != other.isPremium) return false;
    if (plan != other.plan) return false;
    return expiryUtcMs == other.expiryUtcMs;
  }

  static int? _expiryUtcMsFromPatch(Object? value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate().toUtc().millisecondsSinceEpoch;
    if (value is DateTime) return value.toUtc().millisecondsSinceEpoch;
    return null;
  }

  static int? _expiryUtcMsFromFirestore(Object? value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate().toUtc().millisecondsSinceEpoch;
    if (value is DateTime) return value.toUtc().millisecondsSinceEpoch;
    if (value is String) {
      final parsed = DateTime.tryParse(value);
      return parsed?.toUtc().millisecondsSinceEpoch;
    }
    return null;
  }
}
