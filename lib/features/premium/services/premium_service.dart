import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../shared/services/user_service.dart';
import 'package:love_battle/features/premium/data/models/premium_model.dart';
import '../data/repositories/premium_repository.dart';
import 'monetization_analytics_service.dart';

class PremiumService {
  PremiumService._();
  static final PremiumService instance = PremiumService._();
  factory PremiumService() => instance;

  final PremiumRepository _repository = PremiumRepository.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ---------------------------------------------------------------------------
  // Firestore field keys — `/users/{uid}` document.
  // ---------------------------------------------------------------------------

  static const String _kPremiumSoulmateGuessesLeft =
      'premiumSoulmateGuessesLeft';
  static const String _kPremiumSoulmateGuessResetAt =
      'premiumSoulmateGuessResetAt';

  // ---------------------------------------------------------------------------
  // Business constants — single source of truth, no magic numbers elsewhere.
  // ---------------------------------------------------------------------------

  static const int _soulmateGuessQuota = 10;
  static const int _soulmateGuessResetDays = 30;
  static const int _sparkQuota = 5;
  static const int _sparkResetDays = 7;

  /// Prevents redundant Firestore writes when getters are accessed
  /// repeatedly inside widget build methods or tight render loops.
  static const Duration _resetCheckThrottle = Duration(seconds: 5);

  // ---------------------------------------------------------------------------
  // In-memory throttle timestamps (session-scoped, singleton lifetime).
  // ---------------------------------------------------------------------------

  DateTime? _lastSoulmateResetCheck;
  DateTime? _lastSparkResetCheck;

  /// Blocks overlapping Firestore decrements (rapid taps / double callbacks).
  bool _soulmateConsumeInFlight = false;

  /// Dedupes concurrent 30-day reset writes across getters / load paths.
  Future<void>? _soulmateResetPersistInFlight;

  // ---------------------------------------------------------------------------
  // Internal state — local cache mirror; Firestore is authoritative.
  // ---------------------------------------------------------------------------

  PremiumModel get _state => _repository.loadPremiumState();

  // ---------------------------------------------------------------------------
  // Public getters
  // ---------------------------------------------------------------------------

  bool get isPremium {
    final state = _state;
    if (!state.isPremium) return false;
    if (state.expiry == null) return true;
    return state.expiry!.isAfter(DateTime.now());
  }

  /// Free users ALWAYS get 0 — hard block before any reset logic runs.
  ///
  /// Returns the effective count from the local cache mirror, applying the
  /// 30-day reset rule in-memory only. Firestore persistence for resets is
  /// throttled and never triggered on every rebuild.
  int get soulmateGuessesLeft {
    if (!isPremium) return 0; // HARD BLOCK — no reset, no cached leak

    final resolved = _resolveSoulmateGuessFromCache(
      guessesLeft: _state.soulmateGuessesLeft,
      resetAt: _state.soulmateGuessResetAt,
      now: DateTime.now(),
    );

    if (resolved.shouldPersistReset) {
      _scheduleSoulmateGuessResetPersist();
    }

    return resolved.effectiveRemaining;
  }

  int get directMessagesLeft => _state.directMessagesLeft;
  int get boostsLeft => _state.boostsLeft;

  /// Always returns the post-reset count, mirroring soulmateGuessesLeft.
  int get sparksLeft {
    _handleSparkResetIfNeeded();
    return _state.sparksLeft;
  }

  // ---------------------------------------------------------------------------
  // Capability checks
  // ---------------------------------------------------------------------------

  /// Free users are always denied. Premium users must have remaining guesses.
  /// Relies on the hardened [soulmateGuessesLeft] getter which itself
  /// returns 0 for free users and applies the reset for premium users.
  bool canUseExtraSoulmateGuess() {
    if (!isPremium) return false;
    return soulmateGuessesLeft > 0;
  }

  bool canSendDirectMessage() {
    return isPremium || directMessagesLeft > 0;
  }

  /// The [sparksLeft] getter ensures the reset runs before the check.
  bool canSendSpark() {
    return sparksLeft > 0;
  }

  // ---------------------------------------------------------------------------
  // Consumption
  // ---------------------------------------------------------------------------

  /// Atomically decrements the Firestore balance, then syncs the local cache.
  ///
  /// Free users are hard-blocked. Reset is evaluated inside the transaction
  /// so a user returning after 30+ days is never incorrectly blocked.
  Future<bool> consumeSoulmateGuess() async {
    if (!isPremium) return false; // HARD BLOCK — must be first
    if (_soulmateConsumeInFlight) return false;

    final userDoc = UserService().currentUserDoc;
    if (userDoc == null) return false;

    _soulmateConsumeInFlight = true;
    try {
      final consumed = await _firestore.runTransaction<bool>((txn) async {
        final snap = await txn.get(userDoc);
        if (!snap.exists) return false;

        final data = snap.data() ?? <String, dynamic>{};
        final now = DateTime.now();
        final resolved = _resolveSoulmateGuessFromFirestore(data, now);

        final updates = <String, dynamic>{};
        if (resolved.shouldPersistReset) {
          updates[_kPremiumSoulmateGuessesLeft] = resolved.effectiveRemaining;
          updates[_kPremiumSoulmateGuessResetAt] =
              Timestamp.fromDate(resolved.resetAt);
        }

        if (resolved.effectiveRemaining <= 0) {
          if (updates.isNotEmpty) {
            txn.set(userDoc, updates, SetOptions(merge: true));
          }
          return false;
        }

        updates[_kPremiumSoulmateGuessesLeft] =
            resolved.effectiveRemaining - 1;

        txn.set(userDoc, updates, SetOptions(merge: true));
        return true;
      });

      if (consumed) {
        await _syncSoulmateGuessCacheFromFirestore(userDoc);
        MonetizationAnalyticsService.instance
            .logPremiumFeatureUsed('soulmate_guess');
      }
      return consumed;
    } catch (e, st) {
      debugPrint('[PremiumService] consumeSoulmateGuess error: $e\n$st');
      return false;
    } finally {
      _soulmateConsumeInFlight = false;
    }
  }

  bool consumeDirectMessage() {
    if (isPremium) return true;

    final state = _state;
    if (state.directMessagesLeft <= 0) return false;

    _repository.savePremiumState(
      state.copyWith(directMessagesLeft: state.directMessagesLeft - 1),
    );
    return true;
  }

  /// Ensures reset is applied before reading the count.
  bool consumeSpark() {
    _handleSparkResetIfNeeded();

    final state = _state;
    if (state.sparksLeft <= 0) return false;

    _repository.savePremiumState(
      state.copyWith(sparksLeft: state.sparksLeft - 1),
    );
    return true;
  }

  // ---------------------------------------------------------------------------
  // Soulmate guess — Firestore sync (private)
  // ---------------------------------------------------------------------------

  /// Initializes missing Firestore fields for premium users without overwriting
  /// values that already exist.
  Future<void> _ensureSoulmateGuessFieldsOnFirestore(
    DocumentReference<Map<String, dynamic>> userDoc,
    Map<String, dynamic> data,
  ) async {
    final missingGuesses = !data.containsKey(_kPremiumSoulmateGuessesLeft);
    final missingReset = !data.containsKey(_kPremiumSoulmateGuessResetAt);
    if (!missingGuesses && !missingReset) return;

    final patch = <String, dynamic>{};
    if (missingGuesses) {
      patch[_kPremiumSoulmateGuessesLeft] = _soulmateGuessQuota;
    }
    if (missingReset) {
      patch[_kPremiumSoulmateGuessResetAt] =
          Timestamp.fromDate(DateTime.now());
    }

    await userDoc.set(patch, SetOptions(merge: true));
  }

  Future<void> _persistSoulmateGuessToFirestore({
    required int guessesLeft,
    required DateTime resetAt,
  }) async {
    if (!isPremium) return;

    final userDoc = UserService().currentUserDoc;
    if (userDoc == null) return;

    if (_soulmateResetPersistInFlight != null) {
      return _soulmateResetPersistInFlight;
    }

    final future = userDoc.set(
      <String, dynamic>{
        _kPremiumSoulmateGuessesLeft: guessesLeft.clamp(0, _soulmateGuessQuota),
        _kPremiumSoulmateGuessResetAt: Timestamp.fromDate(resetAt),
      },
      SetOptions(merge: true),
    );

    _soulmateResetPersistInFlight = future;
    try {
      await future;
      _syncSoulmateGuessLocalCache(
        guessesLeft: guessesLeft.clamp(0, _soulmateGuessQuota),
        resetAt: resetAt,
      );
    } catch (e, st) {
      debugPrint(
        '[PremiumService] _persistSoulmateGuessToFirestore error: $e\n$st',
      );
    } finally {
      _soulmateResetPersistInFlight = null;
    }
  }

  Future<void> _syncSoulmateGuessCacheFromFirestore(
    DocumentReference<Map<String, dynamic>> userDoc,
  ) async {
    try {
      final snap = await userDoc.get();
      final data = snap.data();
      if (data == null) return;

      final now = DateTime.now();
      final resolved = _resolveSoulmateGuessFromFirestore(data, now);
      _syncSoulmateGuessLocalCache(
        guessesLeft: resolved.effectiveRemaining,
        resetAt: resolved.resetAt,
      );
    } catch (e, st) {
      debugPrint(
        '[PremiumService] _syncSoulmateGuessCacheFromFirestore error: $e\n$st',
      );
    }
  }

  void _syncSoulmateGuessLocalCache({
    required int guessesLeft,
    required DateTime? resetAt,
  }) {
    final state = _state;
    _repository.savePremiumState(
      state.copyWith(
        soulmateGuessesLeft: guessesLeft.clamp(0, _soulmateGuessQuota),
        soulmateGuessResetAt: resetAt,
      ),
    );
  }

  /// Throttled Firestore reset after an optimistic local cache update.
  void _scheduleSoulmateGuessResetPersist() {
    if (!isPremium) return;

    final now = DateTime.now();
    if (!_canRunSoulmateResetCheck(force: false)) return;

    _lastSoulmateResetCheck = now;

    _syncSoulmateGuessLocalCache(
      guessesLeft: _soulmateGuessQuota,
      resetAt: now,
    );

    unawaited(
      _persistSoulmateGuessToFirestore(
        guessesLeft: _soulmateGuessQuota,
        resetAt: now,
      ),
    );
  }

  bool _canRunSoulmateResetCheck({required bool force}) {
    if (force) return true;
    final last = _lastSoulmateResetCheck;
    if (last == null) return true;
    return DateTime.now().difference(last) >= _resetCheckThrottle;
  }

  _ResolvedSoulmateGuess _resolveSoulmateGuessFromCache({
    required int guessesLeft,
    required DateTime? resetAt,
    required DateTime now,
  }) {
    final needsReset = resetAt == null ||
        now.difference(resetAt).inDays >= _soulmateGuessResetDays;

    if (!needsReset) {
      return _ResolvedSoulmateGuess(
        effectiveRemaining: guessesLeft.clamp(0, _soulmateGuessQuota),
        resetAt: resetAt,
        shouldPersistReset: false,
      );
    }

    // Preserve existing guard: skip write when quota is full and timestamp exists.
    if (guessesLeft == _soulmateGuessQuota && resetAt != null) {
      return _ResolvedSoulmateGuess(
        effectiveRemaining: guessesLeft,
        resetAt: resetAt,
        shouldPersistReset: false,
      );
    }

    return _ResolvedSoulmateGuess(
      effectiveRemaining: _soulmateGuessQuota,
      resetAt: now,
      shouldPersistReset: true,
    );
  }

  _ResolvedSoulmateGuess _resolveSoulmateGuessFromFirestore(
    Map<String, dynamic> data,
    DateTime now,
  ) {
    final resetAt = _parseTimestamp(data[_kPremiumSoulmateGuessResetAt]);
    final remaining = _readInt(
      data[_kPremiumSoulmateGuessesLeft],
      defaultValue: _soulmateGuessQuota,
    );

    final needsReset = resetAt == null ||
        now.difference(resetAt).inDays >= _soulmateGuessResetDays;

    if (!needsReset) {
      return _ResolvedSoulmateGuess(
        effectiveRemaining: remaining.clamp(0, _soulmateGuessQuota),
        resetAt: resetAt,
        shouldPersistReset: false,
      );
    }

    if (remaining == _soulmateGuessQuota && resetAt != null) {
      return _ResolvedSoulmateGuess(
        effectiveRemaining: remaining,
        resetAt: resetAt,
        shouldPersistReset: false,
      );
    }

    return _ResolvedSoulmateGuess(
      effectiveRemaining: _soulmateGuessQuota,
      resetAt: now,
      shouldPersistReset: true,
    );
  }

  // ---------------------------------------------------------------------------
  // Spark reset handler (local-only — unchanged)
  // ---------------------------------------------------------------------------

  /// Resets sparks to [_sparkQuota] every [_sparkResetDays].
  ///
  /// Free users retain their single lifetime spark with no periodic reset.
  /// Throttled identically to soulmate guess reset scheduling.
  void _handleSparkResetIfNeeded() {
    if (!isPremium) return;

    final now = DateTime.now();

    if (_lastSparkResetCheck != null &&
        now.difference(_lastSparkResetCheck!) < _resetCheckThrottle) {
      return;
    }
    _lastSparkResetCheck = now;

    final state = _state;
    final lastReset = state.lastSparkResetAt;

    final needsReset =
        lastReset == null || now.difference(lastReset).inDays >= _sparkResetDays;

    if (!needsReset) return;

    _repository.savePremiumState(
      state.copyWith(
        sparksLeft: _sparkQuota,
        lastSparkResetAt: now,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // State management
  // ---------------------------------------------------------------------------

  void setPremiumState(PremiumModel model) {
    _invalidateResetThrottles();
    _repository.savePremiumState(model);
  }

  void setPremiumMock(bool value) {
    _invalidateResetThrottles();
    _repository.savePremiumState(
      PremiumModel(
        isPremium: value,
        expiry: null,
        soulmateGuessesLeft: value ? _soulmateGuessQuota : 0,
        soulmateGuessResetAt: value ? DateTime.now() : null,
        directMessagesLeft: 3,
        boostsLeft: 1,
        sparksLeft: value ? _sparkQuota : 1,
        lastSparkResetAt: DateTime.now(),
      ),
    );
  }

  Future<void> setPremiumForTesting(bool value) async {
    final userDoc = UserService().currentUserDoc;
    if (userDoc == null) return;

    await userDoc.set({
      'isPremium': value,
      'plan': value ? 'monthly' : 'free',
      'premiumExpiry': value
          ? DateTime.now().add(const Duration(days: 30))
          : null,
    }, SetOptions(merge: true));

    await loadFromFirebase();
  }

  /// Syncs premium auth fields and soulmate guess counters from Firestore.
  ///
  /// Firestore is the source of truth for soulmate guess balance; the local
  /// repository is updated as a read-through cache only.
  Future<void> loadFromFirebase() async {
    final userDoc = UserService().currentUserDoc;
    if (userDoc == null) return;

    try {
      var snapshot = await userDoc.get();
      var data = snapshot.data();
      if (data == null) return;

      final isNowPremium = (data['isPremium'] as bool?) ?? false;
      final premiumExpiry = data['premiumExpiry'];

      DateTime? expiry;
      if (premiumExpiry is Timestamp) {
        expiry = premiumExpiry.toDate();
      } else if (premiumExpiry is DateTime) {
        expiry = premiumExpiry;
      }

      final current = _state;
      var soulmateGuessesLeft = 0;
      DateTime? soulmateGuessResetAt;

      if (isNowPremium) {
        await _ensureSoulmateGuessFieldsOnFirestore(userDoc, data);

        snapshot = await userDoc.get();
        data = snapshot.data() ?? data;

        final now = DateTime.now();
        var resolved = _resolveSoulmateGuessFromFirestore(data, now);

        if (resolved.shouldPersistReset) {
          await _persistSoulmateGuessToFirestore(
            guessesLeft: resolved.effectiveRemaining,
            resetAt: resolved.resetAt,
          );
          snapshot = await userDoc.get();
          data = snapshot.data() ?? data;
          resolved = _resolveSoulmateGuessFromFirestore(data, now);
        }

        soulmateGuessesLeft = resolved.effectiveRemaining;
        soulmateGuessResetAt = resolved.resetAt;
      }

      _repository.savePremiumState(
        PremiumModel(
          isPremium: isNowPremium,
          expiry: expiry,
          soulmateGuessesLeft: soulmateGuessesLeft,
          soulmateGuessResetAt:
              isNowPremium ? soulmateGuessResetAt : null,
          directMessagesLeft: current.directMessagesLeft,
          boostsLeft: current.boostsLeft,
          sparksLeft: current.sparksLeft,
          lastSparkResetAt: current.lastSparkResetAt,
        ),
      );

      _invalidateResetThrottles();
    } catch (e, st) {
      debugPrint('[PremiumService] loadFromFirebase error: $e\n$st');
    }
  }

  // ---------------------------------------------------------------------------
  // Parsing helpers
  // ---------------------------------------------------------------------------

  int _readInt(dynamic value, {int defaultValue = 0}) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return defaultValue;
  }

  DateTime? _parseTimestamp(dynamic value) {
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

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  /// Clears in-memory throttles so the next getter access triggers a full
  /// reset evaluation. Call whenever premium state changes externally.
  void _invalidateResetThrottles() {
    _lastSoulmateResetCheck = null;
    _lastSparkResetCheck = null;
  }
}

class _ResolvedSoulmateGuess {
  const _ResolvedSoulmateGuess({
    required this.effectiveRemaining,
    required this.resetAt,
    required this.shouldPersistReset,
  });

  final int effectiveRemaining;
  final DateTime resetAt;
  final bool shouldPersistReset;
}
