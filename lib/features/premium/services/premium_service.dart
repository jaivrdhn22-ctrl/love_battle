import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../shared/services/user_service.dart';
import 'package:love_battle/features/premium/data/models/premium_model.dart';
import '../data/repositories/premium_repository.dart';

class PremiumService {
  PremiumService._();
  static final PremiumService instance = PremiumService._();
  factory PremiumService() => instance;

  final PremiumRepository _repository = PremiumRepository.instance;

  // ---------------------------------------------------------------------------
  // Business constants — single source of truth, no magic numbers elsewhere.
  // ---------------------------------------------------------------------------

  static const int _soulmateGuessQuota = 10;
  static const int _soulmateGuessResetDays = 30;
  static const int _sparkQuota = 5;
  static const int _sparkResetDays = 7;

  /// Prevents redundant repository writes when getters are accessed
  /// repeatedly inside widget build methods or tight render loops.
  static const Duration _resetCheckThrottle = Duration(seconds: 5);

  // ---------------------------------------------------------------------------
  // In-memory throttle timestamps (session-scoped, singleton lifetime).
  // ---------------------------------------------------------------------------

  DateTime? _lastSoulmateResetCheck;
  DateTime? _lastSparkResetCheck;

  // ---------------------------------------------------------------------------
  // Internal state — always reads freshly from the repository.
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
  /// Reset is only applied for premium users, then the fresh state is read.
  int get soulmateGuessesLeft {
    if (!isPremium) return 0; // HARD BLOCK — no reset, no cached leak
    _handleSoulmateGuessResetIfNeeded(force: true);
    return _state.soulmateGuessesLeft;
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

  /// Reset is applied before the count is read so a user returning after
  /// 30+ days is never incorrectly blocked. Free users are hard-blocked
  /// at every gate: isPremium check, getter, and count check.
  bool consumeSoulmateGuess() {
    if (!isPremium) return false; // HARD BLOCK — must be first

    _handleSoulmateGuessResetIfNeeded(force: true);

    final state = _state; // fresh read after potential reset write
    if (state.soulmateGuessesLeft <= 0) return false;

    _repository.savePremiumState(
      state.copyWith(soulmateGuessesLeft: state.soulmateGuessesLeft - 1),
    );
    return true;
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
  // Reset handlers (private)
  // ---------------------------------------------------------------------------

  /// Resets soulmate guesses to [_soulmateGuessQuota] every [_soulmateGuessResetDays].
  ///
  /// Hard-blocked for free users — returns immediately without touching the
  /// repository, so no stale quota can leak into the free-user path.
  ///
  /// Skips the write when the count is already at quota and the reset
  /// timestamp is fresh, preventing redundant repository writes.
  ///
  /// Throttled in-memory to avoid repeated repository writes during rapid
  /// getter access (e.g. Flutter rebuilds calling soulmateGuessesLeft).
  void _handleSoulmateGuessResetIfNeeded({bool force = false}) {
    if (!isPremium) return; // HARD BLOCK — must be first

    final now = DateTime.now();

    if (!force &&
        _lastSoulmateResetCheck != null &&
        now.difference(_lastSoulmateResetCheck!) < _resetCheckThrottle) {
      return;
    }
    _lastSoulmateResetCheck = now;

    final state = _state;
    final lastReset = state.soulmateGuessResetAt;

    final needsReset = lastReset == null ||
        now.difference(lastReset).inDays >= _soulmateGuessResetDays;

    if (!needsReset) return;

    // Avoid a write when the quota is already correct and only the timestamp
    // would change — guards against spurious writes on repeated cold starts.
    if (state.soulmateGuessesLeft == _soulmateGuessQuota && lastReset != null) {
      return;
    }

    _repository.savePremiumState(
      state.copyWith(
        soulmateGuessesLeft: _soulmateGuessQuota,
        soulmateGuessResetAt: now,
      ),
    );
  }

  /// Resets sparks to [_sparkQuota] every [_sparkResetDays].
  ///
  /// Free users retain their single lifetime spark with no periodic reset.
  /// Throttled identically to [_handleSoulmateGuessResetIfNeeded].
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

  /// Syncs premium auth fields (isPremium, expiry) from Firestore while
  /// preserving all locally-tracked counters and reset timestamps.
  ///
  /// Throttles are invalidated so reset checks run fresh on next access.
  Future<void> loadFromFirebase() async {
    final userDoc = UserService().currentUserDoc;
    if (userDoc == null) return;

    final snapshot = await userDoc.get();
    final data = snapshot.data();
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
    _repository.savePremiumState(
      PremiumModel(
        isPremium: isNowPremium,
        expiry: expiry,
        // If the user's premium status has lapsed, zero out the quota so
        // no stale count survives a free → expired → free transition.
        soulmateGuessesLeft: isNowPremium ? current.soulmateGuessesLeft : 0,
        soulmateGuessResetAt: isNowPremium ? current.soulmateGuessResetAt : null,
        directMessagesLeft: current.directMessagesLeft,
        boostsLeft: current.boostsLeft,
        sparksLeft: current.sparksLeft,
        lastSparkResetAt: current.lastSparkResetAt,
      ),
    );

    // Force fresh reset checks after a Firebase sync — premium status may
    // have changed (e.g. subscription renewed or expired).
    _invalidateResetThrottles();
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