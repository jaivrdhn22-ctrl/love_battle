import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../premium/services/monetization_analytics_service.dart';
import '../../premium/services/premium_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../models/boost_completed_session.dart';
import 'boost_session_storage.dart';

/// Result of a boost activation attempt (quota + session gates).
enum BoostActivationResult {
  success,
  notPremium,
  noQuotaRemaining,
  alreadyActive,
  failed,
}

/// Production boost visibility window: synced with Firestore on `users/{uid}`.
///
/// Firestore fields: `isBoostActive`, `boostStartedAt`, `boostEndsAt`,
/// `lastBoostUsedAt`, `boostsRemaining`, `boostQuotaResetAt`, `boostStats`,
/// `currentBoostSession`.
class BoostService {
  BoostService._();
  static final BoostService instance = BoostService._();
  factory BoostService() => instance;

  static const Duration _boostDuration = Duration(minutes: 30);

  static const String _kIsBoostActive = 'isBoostActive';
  static const String _kBoostStartedAt = 'boostStartedAt';
  static const String _kBoostEndsAt = 'boostEndsAt';
  static const String _kLastBoostUsedAt = 'lastBoostUsedAt';
  static const String _kBoostsRemaining = 'boostsRemaining';
  static const String _kBoostQuotaResetAt = 'boostQuotaResetAt';
  static const String _kBoostStats = 'boostStats';
  static const String _kCurrentBoostSession = 'currentBoostSession';

  static const int _monthlyBoostQuota = 3;

  final PremiumService _premium = PremiumService.instance;
  final UserService _userService = UserService();
  final AuthService _authService = AuthService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const Duration _impressionDedupWindow = Duration(minutes: 10);

  /// Last successful impression time per (viewer, boosted profile).
  final Map<String, DateTime> _impressionDedup = {};

  /// First successful boost-like increment per (liker, receiver) this process.
  final Set<String> _likeBoostCounted = {};

  /// Pairs that fully completed both-sided boost match increments.
  final Set<String> _matchPairBoostCounted = {};

  DateTime? _boostEndsAt;
  bool _activateInFlight = false;

  /// Live `currentBoostSession` counters for the expanded active boost card.
  final ValueNotifier<BoostLiveSessionStats> liveSessionStats =
      ValueNotifier<BoostLiveSessionStats>(BoostLiveSessionStats.zero);

  /// Monthly boosts remaining — synced from Firestore (`boostsRemaining`).
  final ValueNotifier<int> boostsRemaining = ValueNotifier(0);

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// True when the current wall-clock time is inside a non-expired boost window.
  bool get isBoostActive {
    _reconcileExpiryFromClock();
    final ends = _boostEndsAt;
    if (ends == null) return false;
    return ends.isAfter(DateTime.now());
  }

  /// Time until the boost end timestamp, or [Duration.zero] if not boosting.
  Duration get remainingBoostTime {
    _reconcileExpiryFromClock();
    final ends = _boostEndsAt;
    if (ends == null || !ends.isAfter(DateTime.now())) {
      return Duration.zero;
    }
    return ends.difference(DateTime.now());
  }

  /// Loads `boostsRemaining` from Firestore, applying monthly reset when due.
  Future<int> refreshBoostQuota() async {
    if (!_premium.isPremium) {
      boostsRemaining.value = 0;
      return 0;
    }

    final userDoc = _userService.currentUserDoc;
    if (userDoc == null) return boostsRemaining.value;

    try {
      final remaining = await _firestore.runTransaction<int>((txn) async {
        final snap = await txn.get(userDoc);
        final data = snap.data() ?? <String, dynamic>{};
        final quota = _resolveBoostQuota(data, DateTime.now());
        if (quota.needsPersist) {
          txn.set(
            userDoc,
            <String, dynamic>{
              _kBoostsRemaining: quota.remaining,
              _kBoostQuotaResetAt: Timestamp.fromDate(quota.resetAt),
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
        }
        return quota.remaining;
      });
      boostsRemaining.value = remaining;
      return remaining;
    } catch (e, st) {
      debugPrint('[BoostService] refreshBoostQuota error: $e\n$st');
      return boostsRemaining.value;
    }
  }

  /// Activates a 30-minute boost for premium users with remaining boosts.
  ///
  /// Quota is read and decremented atomically in Firestore (source of truth).
  Future<BoostActivationResult> activateBoost() async {
    if (_activateInFlight) return BoostActivationResult.failed;
    _activateInFlight = true;
    try {
      if (!_premium.isPremium) return BoostActivationResult.notPremium;

      final userDoc = _userService.currentUserDoc;
      if (userDoc == null) return BoostActivationResult.failed;

      await syncBoostState();
      _reconcileExpiryFromClock();
      if (isBoostActive) return BoostActivationResult.alreadyActive;

      final started = DateTime.now();
      final ends = started.add(_boostDuration);

      try {
        final result = await _firestore
            .runTransaction<BoostActivationResult>((txn) async {
          final snap = await txn.get(userDoc);
          if (!snap.exists) return BoostActivationResult.failed;
          final data = snap.data() ?? <String, dynamic>{};

          if (_isBoostWindowActiveForDoc(data)) {
            return BoostActivationResult.alreadyActive;
          }

          final quota = _resolveBoostQuota(data, DateTime.now());
          if (quota.remaining <= 0) {
            if (quota.needsPersist) {
              txn.set(
                userDoc,
                <String, dynamic>{
                  _kBoostsRemaining: quota.remaining,
                  _kBoostQuotaResetAt: Timestamp.fromDate(quota.resetAt),
                  'updatedAt': FieldValue.serverTimestamp(),
                },
                SetOptions(merge: true),
              );
            }
            return BoostActivationResult.noQuotaRemaining;
          }

          txn.set(
            userDoc,
            <String, dynamic>{
              _kIsBoostActive: true,
              _kBoostStartedAt: Timestamp.fromDate(started),
              _kBoostEndsAt: Timestamp.fromDate(ends),
              _kLastBoostUsedAt: FieldValue.serverTimestamp(),
              _kBoostsRemaining: quota.remaining - 1,
              _kBoostQuotaResetAt: Timestamp.fromDate(quota.resetAt),
              _kCurrentBoostSession: <String, dynamic>{
                'impressions': 0,
                'likes': 0,
                'matches': 0,
                'startedAt': Timestamp.fromDate(started),
              },
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
          return BoostActivationResult.success;
        });

        if (result == BoostActivationResult.success) {
          _boostEndsAt = ends;
          liveSessionStats.value = BoostLiveSessionStats.zero;
          MonetizationAnalyticsService.instance
              .logPremiumFeatureUsed('profile_boost');
        }

        await refreshBoostQuota();
        return result;
      } catch (e, st) {
        debugPrint('[BoostService] activateBoost Firestore error: $e\n$st');
        return BoostActivationResult.failed;
      }
    } finally {
      _activateInFlight = false;
    }
  }

  /// Loads boost timestamps from Firestore and refreshes in-memory boost state.
  /// Finalizes expired sessions (persists [lastCompletedBoostSession], sets
  /// `boostCompletionPending`, clears server fields).
  Future<void> syncBoostState() async {
    final userDoc = _userService.currentUserDoc;
    if (userDoc == null) {
      _clearLocalBoostState();
      liveSessionStats.value = BoostLiveSessionStats.zero;
      return;
    }

    try {
      final snapshot = await userDoc.get();
      if (!snapshot.exists) {
        _clearLocalBoostState();
        liveSessionStats.value = BoostLiveSessionStats.zero;
        return;
      }

      final data = snapshot.data();
      if (data == null) {
        _clearLocalBoostState();
        liveSessionStats.value = BoostLiveSessionStats.zero;
        return;
      }

      final ends = _parseFirestoreDateTime(data[_kBoostEndsAt]);
      final now = DateTime.now();

      if (ends != null && ends.isAfter(now)) {
        _boostEndsAt = ends;
        _updateLiveStatsFromData(data);
        return;
      }

      await _finalizeBoostSessionIfExpired(userDoc, data);
    } catch (e, st) {
      debugPrint('[BoostService] syncBoostState error: $e\n$st');
    }
  }

  /// Light pull for live analytics on the active boost card (no recommendation impact).
  Future<void> refreshLiveSessionStats() async {
    if (!isBoostActive) return;
    final userDoc = _userService.currentUserDoc;
    if (userDoc == null) return;
    try {
      final snap = await userDoc.get();
      final data = snap.data();
      if (data == null) return;
      if (!_isBoostWindowActiveForDoc(data)) return;
      _updateLiveStatsFromData(data);
    } catch (e, st) {
      debugPrint('[BoostService] refreshLiveSessionStats error: $e\n$st');
    }
  }

  /// Counts one discover impression for [profileOwnerUid] when their boost window
  /// is active (server-side check inside a transaction).
  Future<void> trackBoostImpression(String profileOwnerUid) async {
    final viewer = _authService.currentUser?.uid;
    if (viewer == null || viewer.isEmpty) return;
    if (profileOwnerUid.isEmpty || viewer == profileOwnerUid) return;

    final dedupKey = '$viewer|$profileOwnerUid';
    final last = _impressionDedup[dedupKey];
    if (last != null &&
        DateTime.now().difference(last) < _impressionDedupWindow) {
      return;
    }

    final ok = await _incrementBoostMetric(
      userId: profileOwnerUid,
      sessionKey: 'impressions',
      totalKey: 'totalImpressions',
    );
    if (ok) {
      _impressionDedup[dedupKey] = DateTime.now();
    }
  }

  /// [receiverUid] received a new like (caller is the liker).
  Future<void> trackBoostLike(String receiverUid) async {
    final liker = _authService.currentUser?.uid;
    if (liker == null || liker.isEmpty || receiverUid.isEmpty) return;
    if (liker == receiverUid) return;

    final pairKey = '$liker|$receiverUid';
    if (_likeBoostCounted.contains(pairKey)) return;

    final ok = await _incrementBoostMetric(
      userId: receiverUid,
      sessionKey: 'likes',
      totalKey: 'totalLikes',
    );
    if (ok) {
      _likeBoostCounted.add(pairKey);
    }
  }

  /// Both users get one boost match increment each, at most once per pair
  /// per process (guards duplicate service callbacks / rematch edge cases).
  Future<void> trackBoostMatchPair(String uid1, String uid2) async {
    if (uid1.isEmpty || uid2.isEmpty || uid1 == uid2) return;
    final sorted = [uid1, uid2]..sort();
    final pairKey = '${sorted[0]}|${sorted[1]}';
    if (_matchPairBoostCounted.contains(pairKey)) return;

    final ok1 = await _incrementBoostMetric(
      userId: uid1,
      sessionKey: 'matches',
      totalKey: 'totalMatches',
    );
    final ok2 = await _incrementBoostMetric(
      userId: uid2,
      sessionKey: 'matches',
      totalKey: 'totalMatches',
    );
    if (ok1 && ok2) {
      _matchPairBoostCounted.add(pairKey);
    }
  }

  /// Clears expired boost fields in Firestore and persists completion UX when needed.
  Future<void> clearExpiredBoost() async {
    final userDoc = _userService.currentUserDoc;
    if (userDoc == null) {
      _reconcileExpiryFromClock();
      return;
    }

    try {
      final snapshot = await userDoc.get();
      if (!snapshot.exists) {
        _clearLocalBoostState();
        liveSessionStats.value = BoostLiveSessionStats.zero;
        return;
      }

      final data = snapshot.data();
      if (data == null) {
        _clearLocalBoostState();
        liveSessionStats.value = BoostLiveSessionStats.zero;
        return;
      }

      await _finalizeBoostSessionIfExpired(userDoc, data);
    } catch (e, st) {
      debugPrint('[BoostService] clearExpiredBoost error: $e\n$st');
      _reconcileExpiryFromClock();
    }
  }

  // ---------------------------------------------------------------------------
  // Private
  // ---------------------------------------------------------------------------

  void _reconcileExpiryFromClock() {
    final ends = _boostEndsAt;
    if (ends != null && !ends.isAfter(DateTime.now())) {
      _boostEndsAt = null;
    }
  }

  void _clearLocalBoostState() {
    _boostEndsAt = null;
  }

  void _updateLiveStatsFromData(Map<String, dynamic> data) {
    liveSessionStats.value = _parseSessionCounts(data[_kCurrentBoostSession]);
  }

  BoostLiveSessionStats _parseSessionCounts(dynamic raw) {
    if (raw is! Map) return BoostLiveSessionStats.zero;
    final m = Map<String, dynamic>.from(raw);
    return BoostLiveSessionStats(
      impressions: _readInt(m['impressions']),
      likes: _readInt(m['likes']),
      matches: _readInt(m['matches']),
    );
  }

  int _readInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return 0;
  }

  bool _isBoostWindowActiveForDoc(Map<String, dynamic> data) {
    var active = data[_kIsBoostActive] == true;
    final ends = _parseFirestoreDateTime(data[_kBoostEndsAt]);
    final now = DateTime.now();
    if (ends == null || !ends.isAfter(now)) {
      active = false;
    }
    return active;
  }

  Future<void> _finalizeBoostSessionIfExpired(
    DocumentReference<Map<String, dynamic>> userDoc,
    Map<String, dynamic> data,
  ) async {
    if (_isBoostWindowActiveForDoc(data)) return;

    final hasBoostArtifacts = data[_kIsBoostActive] == true ||
        data[_kBoostEndsAt] != null ||
        data[_kBoostStartedAt] != null ||
        data[_kCurrentBoostSession] != null;

    if (!hasBoostArtifacts) {
      _clearLocalBoostState();
      liveSessionStats.value = BoostLiveSessionStats.zero;
      return;
    }

    final ends =
        _parseFirestoreDateTime(data[_kBoostEndsAt]) ?? DateTime.now();
    final freshSnapshot = await userDoc.get();
    final freshData = freshSnapshot.data();
    final counts = _parseSessionCounts(
      freshData?[_kCurrentBoostSession],
    );

    final storage = BoostSessionStorage.instance;
    final last = await storage.loadLastCompletedSession();
    final pending = await storage.isCompletionPending();
    final endedMs = ends.millisecondsSinceEpoch;
    final sameSessionAsStored =
        last != null && last.endedAt.millisecondsSinceEpoch == endedMs;

    if (sameSessionAsStored && !pending) {
      await _wipeBoostFieldsOnFirestore(userDoc);
      _clearLocalBoostState();
      liveSessionStats.value = BoostLiveSessionStats.zero;
      return;
    }

    if (!sameSessionAsStored) {
      await storage.saveCompletedSessionPending(
        session: BoostCompletedSession(
          impressions: counts.impressions,
          likes: counts.likes,
          matches: counts.matches,
          endedAt: ends,
        ),
      );
    }

    await _wipeBoostFieldsOnFirestore(userDoc);
    _clearLocalBoostState();
    liveSessionStats.value = BoostLiveSessionStats.zero;
  }

  Future<void> _wipeBoostFieldsOnFirestore(
    DocumentReference<Map<String, dynamic>> userDoc,
  ) async {
    try {
      await userDoc.set(
        <String, dynamic>{
          _kIsBoostActive: false,
          _kBoostStartedAt: FieldValue.delete(),
          _kBoostEndsAt: FieldValue.delete(),
          _kCurrentBoostSession: FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (e, st) {
      debugPrint('[BoostService] wipe boost fields error: $e\n$st');
    }
  }

  /// Increments [sessionKey] inside `currentBoostSession` and [totalKey] inside
  /// `boostStats` for [userId], but only while their boost window is still live.
  ///
  /// The target document is resolved by querying the `uid` field rather than
  /// assuming `documentId == uid`, which was the root cause of counters staying
  /// at 0 when Firestore document IDs differ from the auth UID.
  ///
  /// Returns `true` only when a Firestore transaction applied an [update] with
  /// nested increments (no local-only metric changes).
  Future<bool> _incrementBoostMetric({
    required String userId,
    required String sessionKey,
    required String totalKey,
  }) async {
    if (userId.isEmpty) return false;

    try {
      final query = await _firestore
          .collection('users')
          .where('uid', isEqualTo: userId)
          .limit(1)
          .get();

      if (query.docs.isEmpty) {
        debugPrint('[BoostTrack] increment failed: no user doc for $userId');
        return false;
      }

      final ref = query.docs.first.reference;

      final applied = await _firestore.runTransaction<bool>((txn) async {
        final snap = await txn.get(ref);
        if (!snap.exists) return false;
        final data = snap.data();
        if (data == null) return false;
        if (!_isBoostWindowActiveForDoc(data)) return false;

        txn.update(
          ref,
          <String, dynamic>{
            '$_kBoostStats.$totalKey': FieldValue.increment(1),
            '$_kCurrentBoostSession.$sessionKey': FieldValue.increment(1),
          },
        );
        return true;
      });

      if (applied) {
        debugPrint('[BoostTrack] increment success');
      }
      return applied;
    } catch (e) {
      debugPrint('[BoostTrack] increment failed: $e');
      return false;
    }
  }

  DateTime? _parseFirestoreDateTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) {
      try {
        return value.toDate();
      } catch (_) {
        return null;
      }
    }
    if (value is DateTime) return value;
    return null;
  }

  static DateTime _startOfNextCalendarMonth(DateTime from) {
    if (from.month == 12) {
      return DateTime(from.year + 1, 1, 1);
    }
    return DateTime(from.year, from.month + 1, 1);
  }

  _ResolvedBoostQuota _resolveBoostQuota(
    Map<String, dynamic> data,
    DateTime now,
  ) {
    final resetAtStored = _parseFirestoreDateTime(data[_kBoostQuotaResetAt]);
    var remaining = _readInt(data[_kBoostsRemaining]);
    var needsPersist = false;

    if (resetAtStored == null) {
      final resetAt = _startOfNextCalendarMonth(now);
      if (data[_kBoostsRemaining] == null) {
        remaining = _monthlyBoostQuota;
      }
      return _ResolvedBoostQuota(
        remaining: remaining,
        resetAt: resetAt,
        needsPersist: true,
      );
    }

    if (now.isAfter(resetAtStored)) {
      return _ResolvedBoostQuota(
        remaining: _monthlyBoostQuota,
        resetAt: _startOfNextCalendarMonth(now),
        needsPersist: true,
      );
    }

    if (data[_kBoostsRemaining] == null) {
      remaining = _monthlyBoostQuota;
      needsPersist = true;
    }

    return _ResolvedBoostQuota(
      remaining: remaining,
      resetAt: resetAtStored,
      needsPersist: needsPersist,
    );
  }
}

class _ResolvedBoostQuota {
  const _ResolvedBoostQuota({
    required this.remaining,
    required this.resetAt,
    required this.needsPersist,
  });

  final int remaining;
  final DateTime resetAt;
  final bool needsPersist;
}