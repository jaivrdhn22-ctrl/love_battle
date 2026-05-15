import 'package:firebase_auth/firebase_auth.dart';

import '../models/premium_model.dart';

class PremiumRepository {
  PremiumRepository._();
  static final PremiumRepository instance = PremiumRepository._();

  static const String _premiumKeyPrefix = 'premium_state_';

  /// In-memory premium cache keyed by `premium_state_<Firebase UID>`.
  /// Never use a non-UID key — that would leak state across accounts.
  ///
  /// Soulmate guess balance is mirrored here after every Firestore read/write;
  /// `/users/{uid}` (`premiumSoulmateGuessesLeft`, `premiumSoulmateGuessResetAt`)
  /// is authoritative via [PremiumService].
  final Map<String, PremiumModel> _premiumStateByStorageKey = {};

  String? _storageKeyForCurrentUser() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return null;
    return '$_premiumKeyPrefix$uid';
  }

  PremiumModel loadPremiumState() {
    final key = _storageKeyForCurrentUser();
    if (key == null) {
      return const PremiumModel.freeDefaults();
    }
    return _premiumStateByStorageKey[key] ?? const PremiumModel.freeDefaults();
  }

  void savePremiumState(PremiumModel state) {
    final key = _storageKeyForCurrentUser();
    if (key == null) {
      return;
    }
    _premiumStateByStorageKey[key] = state;
    // DEBUG: confirm sync
    print(
        "🔥 Premium state updated ($key): isPremium=${state.isPremium}, expiry=${state.expiry}");
  }

  /// Drops cached premium state for the signed-in user only.
  void clearPremiumState() {
    final key = _storageKeyForCurrentUser();
    if (key == null) return;
    _premiumStateByStorageKey.remove(key);
  }

  void reset() {
    clearPremiumState();
  }
}
