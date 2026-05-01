import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/services/user_service.dart';
import '../data/models/premium_model.dart';
import '../data/repositories/premium_repository.dart';

class PremiumService {
  PremiumService._();
  static final PremiumService instance = PremiumService._();
  factory PremiumService() => instance;

  final PremiumRepository _repository = PremiumRepository.instance;

  PremiumModel get _state => _repository.loadPremiumState();

  bool get isPremium {
    if (!_state.isPremium) return false;

    if (_state.expiry == null) return true;

    return _state.expiry!.isAfter(DateTime.now());
  }

  int get soulmateGuessesLeft => _state.soulmateGuessesLeft;
  int get directMessagesLeft => _state.directMessagesLeft;
  int get boostsLeft => _state.boostsLeft;
  int get sparksLeft => _state.sparksLeft;

  bool canUseExtraSoulmateGuess() {
    return isPremium || soulmateGuessesLeft > 0;
  }

  bool canSendDirectMessage() {
    return isPremium || directMessagesLeft > 0;
  }

  bool canSendSpark() {
    _handleSparkResetIfNeeded();

    return sparksLeft > 0;
  }

  bool consumeSoulmateGuess() {
    if (isPremium) return true;
    if (soulmateGuessesLeft <= 0) return false;

    _repository.savePremiumState(
      _state.copyWith(soulmateGuessesLeft: soulmateGuessesLeft - 1),
    );
    return true;
  }

  bool consumeDirectMessage() {
    if (isPremium) return true;
    if (directMessagesLeft <= 0) return false;

    _repository.savePremiumState(
      _state.copyWith(directMessagesLeft: directMessagesLeft - 1),
    );
    return true;
  }

  bool consumeSpark() {
    _handleSparkResetIfNeeded();

    if (_state.sparksLeft <= 0) return false;

    _repository.savePremiumState(
      _state.copyWith(
        sparksLeft: _state.sparksLeft - 1,
      ),
    );

    return true;
  }

  void _handleSparkResetIfNeeded() {
    // FREE USERS -> no reset (lifetime 1 spark)
    if (!isPremium) return;

    final now = DateTime.now();
    final lastReset = _state.lastSparkResetAt;

    // First time setup
    if (lastReset == null) {
      _repository.savePremiumState(
        _state.copyWith(
          sparksLeft: 5,
          lastSparkResetAt: now,
        ),
      );
      return;
    }

    final difference = now.difference(lastReset).inDays;

    // Reset after 7 days
    if (difference >= 7) {
      _repository.savePremiumState(
        _state.copyWith(
          sparksLeft: 5,
          lastSparkResetAt: now,
        ),
      );
    }
  }

  void setPremiumState(PremiumModel model) {
    _repository.savePremiumState(model);
  }

  void setPremiumMock(bool value) {
    _repository.savePremiumState(
      PremiumModel(
        isPremium: value,
        expiry: null,
        soulmateGuessesLeft: 3,
        directMessagesLeft: 3,
        boostsLeft: 1,
        sparksLeft: value ? 5 : 1,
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
      'premiumExpiry': value ? DateTime.now().add(const Duration(days: 30)) : null,
    }, SetOptions(merge: true));

    // Reload state after update
    await loadFromFirebase();
  }

  Future<void> loadFromFirebase() async {
    final userDoc = UserService().currentUserDoc;
    if (userDoc == null) return;

    final snapshot = await userDoc.get();
    final data = snapshot.data();
    if (data == null) return;

    final isPremium = (data['isPremium'] as bool?) ?? false;
    final premiumExpiry = data['premiumExpiry'];

    DateTime? expiry;
    if (premiumExpiry is Timestamp) {
      expiry = premiumExpiry.toDate();
    } else if (premiumExpiry is DateTime) {
      expiry = premiumExpiry;
    }

    final current = _state;

    _repository.savePremiumState(
      PremiumModel(
        isPremium: isPremium,
        expiry: expiry,
        soulmateGuessesLeft: current.soulmateGuessesLeft,
        directMessagesLeft: current.directMessagesLeft,
        boostsLeft: current.boostsLeft,
        sparksLeft: current.sparksLeft,
        lastSparkResetAt: current.lastSparkResetAt,
      ),
    );
  }
}
