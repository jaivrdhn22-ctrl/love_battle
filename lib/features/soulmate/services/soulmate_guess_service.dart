import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../profile/models/profile_model.dart';
import '../../premium/services/paywall_service.dart';
import '../../premium/services/premium_service.dart';
import 'soulmate_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/services/recommendation_service.dart';

/// Game state stored in Firestore
class SoulmateGameState {
  final String? soulmateUid;
  final bool gameUnlocked;
  final bool guessed;
  final bool correct;
  final DateTime? lastAttemptAt;
  final DateTime? cooldownUntil;

  /// DEPRECATED: kept in toFirestore for backward-compat reads; no longer drives eligibility.
  final bool permanentlyRevealed;

  final DateTime? lastPlayedAt;
  final String? lastSoulmateHash;

  // ── Cycle-based fields ────────────────────────────────────────────────────
  /// How many guess attempts have been made in the current cycle.
  final int attemptsUsed;

  /// When the current cycle started (set on _startNewCycle or first soulmate save).
  final DateTime? cycleStartedAt;

  /// Monotonically-incrementing counter; bumped every time a new cycle starts.
  final int cycleId;

  /// UID of the most recently correctly revealed soulmate; excluded from the
  /// immediate next cycle selection (not a permanent blacklist).
  final String? lastRevealedSoulmateUid;
  // ──────────────────────────────────────────────────────────────────────────

  SoulmateGameState({
    this.soulmateUid,
    this.gameUnlocked = false,
    this.guessed = false,
    this.correct = false,
    this.lastAttemptAt,
    this.cooldownUntil,
    this.permanentlyRevealed = false,
    this.lastPlayedAt,
    this.lastSoulmateHash,
    this.attemptsUsed = 0,
    this.cycleStartedAt,
    this.cycleId = 0,
    this.lastRevealedSoulmateUid,
  });

  factory SoulmateGameState.fromFirestore(Map<String, dynamic>? data) {
    if (data == null) {
      return SoulmateGameState();
    }

    DateTime? lastAttemptAt;
    if (data['lastAttemptAt'] is Timestamp) {
      lastAttemptAt = (data['lastAttemptAt'] as Timestamp).toDate();
    }

    DateTime? cooldownUntil;
    if (data['cooldownUntil'] is Timestamp) {
      cooldownUntil = (data['cooldownUntil'] as Timestamp).toDate();
    }

    DateTime? lastPlayedAt;
    if (data['lastPlayedAt'] is Timestamp) {
      lastPlayedAt = (data['lastPlayedAt'] as Timestamp).toDate();
    }

    DateTime? cycleStartedAt;
    if (data['cycleStartedAt'] is Timestamp) {
      cycleStartedAt = (data['cycleStartedAt'] as Timestamp).toDate();
    }

    return SoulmateGameState(
      soulmateUid: data['soulmateUid']?.toString(),
      gameUnlocked: data['gameUnlocked'] == true,
      guessed: data['guessed'] == true,
      correct: data['correct'] == true,
      lastAttemptAt: lastAttemptAt,
      cooldownUntil: cooldownUntil,
      permanentlyRevealed: data['permanentlyRevealed'] == true,
      lastPlayedAt: lastPlayedAt,
      lastSoulmateHash: data['lastSoulmateHash']?.toString(),
      attemptsUsed: (data['attemptsUsed'] as int?) ?? 0,
      cycleStartedAt: cycleStartedAt,
      cycleId: (data['cycleId'] as int?) ?? 0,
      lastRevealedSoulmateUid: data['lastRevealedSoulmateUid']?.toString(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      if (soulmateUid != null) 'soulmateUid': soulmateUid,
      'gameUnlocked': gameUnlocked,
      'guessed': guessed,
      'correct': correct,
      if (lastAttemptAt != null)
        'lastAttemptAt': Timestamp.fromDate(lastAttemptAt!),
      if (cooldownUntil != null)
        'cooldownUntil': Timestamp.fromDate(cooldownUntil!),
      // Write permanentlyRevealed for backward compat but never read it for eligibility.
      'permanentlyRevealed': permanentlyRevealed,
      if (lastPlayedAt != null) 'lastPlayedAt': Timestamp.fromDate(lastPlayedAt!),
      if (lastSoulmateHash != null) 'lastSoulmateHash': lastSoulmateHash,
      'attemptsUsed': attemptsUsed,
      if (cycleStartedAt != null)
        'cycleStartedAt': Timestamp.fromDate(cycleStartedAt!),
      'cycleId': cycleId,
      if (lastRevealedSoulmateUid != null)
        'lastRevealedSoulmateUid': lastRevealedSoulmateUid,
    };
  }

  /// Convenience copy-with helper used internally.
  SoulmateGameState copyWith({
    String? soulmateUid,
    bool? gameUnlocked,
    bool? guessed,
    bool? correct,
    DateTime? lastAttemptAt,
    DateTime? cooldownUntil,
    bool? permanentlyRevealed,
    DateTime? lastPlayedAt,
    String? lastSoulmateHash,
    int? attemptsUsed,
    DateTime? cycleStartedAt,
    int? cycleId,
    String? lastRevealedSoulmateUid,
    // Sentinel to allow explicitly setting nullable fields to null.
    bool clearCooldown = false,
    bool clearSoulmateUid = false,
  }) {
    return SoulmateGameState(
      soulmateUid: clearSoulmateUid ? null : (soulmateUid ?? this.soulmateUid),
      gameUnlocked: gameUnlocked ?? this.gameUnlocked,
      guessed: guessed ?? this.guessed,
      correct: correct ?? this.correct,
      lastAttemptAt: lastAttemptAt ?? this.lastAttemptAt,
      cooldownUntil: clearCooldown ? null : (cooldownUntil ?? this.cooldownUntil),
      permanentlyRevealed: permanentlyRevealed ?? this.permanentlyRevealed,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      lastSoulmateHash: lastSoulmateHash ?? this.lastSoulmateHash,
      attemptsUsed: attemptsUsed ?? this.attemptsUsed,
      cycleStartedAt: cycleStartedAt ?? this.cycleStartedAt,
      cycleId: cycleId ?? this.cycleId,
      lastRevealedSoulmateUid:
          lastRevealedSoulmateUid ?? this.lastRevealedSoulmateUid,
    );
  }
}

/// Service for managing Soulmate Guess Game.
///
/// Cycle system overview
/// ─────────────────────
/// • A "cycle" is one 48-hour window in which the user can guess their soulmate.
/// • Free users get 1 attempt per cycle.
/// • Premium users may consume extra guesses within the same cycle.
/// • After 48 h (or after a correct guess that set cooldownUntil), a fresh cycle
///   begins automatically: new soulmate is chosen, attempts reset to 0.
/// • The game loops forever — there is no terminal state.
///
/// Error Handling:
/// - All failures are logged internally for debugging.
/// - Failures gracefully skip the current session without disabling future games.
/// - No crashes or permanent state changes on errors.
class SoulmateGuessService {
  // Safe singleton pattern - no factory recursion.
  SoulmateGuessService._();
  static final SoulmateGuessService instance = SoulmateGuessService._();

  // Factory constructor returns the instance (safe, no recursion).
  factory SoulmateGuessService() => instance;

  // Static Firestore instance - created once, safe from recursion.
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Lazy initialization - get instances only when needed, not in constructor.
  // This prevents circular dependency with RecommendationService.
  AuthService get _authService => AuthService();
  UserService get _userService => UserService();
  RecommendationService get _recommendationService =>
      RecommendationService.instance;
  final Random _random = Random();

  // Session tracking (in-memory only, resets on app restart).
  AmityProfile? _cachedSoulmateCandidate;
  List<AmityProfile>? _cachedDecoys;

  // Cache for game state to avoid repeated Firestore reads.
  SoulmateGameState? _cachedGameState;

  // Protection flag to prevent repeated eligibility checks.
  bool _alreadyChecked = false;
  bool? _cachedEligibilityResult;

  /// Minimum compatibility threshold for game eligibility.
  static const int _minCompatibilityThreshold = 80;

  /// Duration of one game cycle.
  static const Duration _cycleDuration = Duration(hours: 48);

  // ── Firestore helpers ─────────────────────────────────────────────────────

  DocumentReference<Map<String, dynamic>> _getGameStateRef(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('soulmateGame')
        .doc('state');
  }

  Future<SoulmateGameState> _loadGameState() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return SoulmateGameState();

      if (_cachedGameState != null) return _cachedGameState!;

      final doc = await _getGameStateRef(currentUid).get();
      final state = SoulmateGameState.fromFirestore(doc.data());
      _cachedGameState = state;
      return state;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Error loading game state: $e');
      }
      return SoulmateGameState();
    }
  }

  Future<void> _saveGameState(SoulmateGameState state) async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return;

      await _getGameStateRef(currentUid)
          .set(state.toFirestore(), SetOptions(merge: true));
      _cachedGameState = state;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Error saving game state: $e');
      }
    }
  }

  // ── Cycle helpers ─────────────────────────────────────────────────────────

  /// Returns true when the 48-hour window for the current cycle has elapsed,
  /// OR when no cycle has ever been started (first launch).
  bool _isCycleExpired(SoulmateGameState state) {
    if (state.cycleStartedAt == null) return true;
    final now = DateTime.now();
    return now.difference(state.cycleStartedAt!) >= _cycleDuration;
  }

  /// Returns true when the user is currently in a cooldown period.
  /// This applies after a correct guess or after a free-user wrong guess.
  bool _isInCooldown(SoulmateGameState state) {
    if (state.cooldownUntil == null) return false;
    return DateTime.now().isBefore(state.cooldownUntil!);
  }

  /// Start a brand-new cycle: find a fresh soulmate candidate and reset counters.
  /// Returns the new [SoulmateGameState], or null on failure (graceful skip).
  Future<SoulmateGameState?> _startNewCycle(SoulmateGameState current) async {
    try {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] _startNewCycle: Starting new cycle (cycleId=${current.cycleId + 1})');
      }

      final candidate = await _findSoulmateCandidate();
      if (candidate == null) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _startNewCycle: No soulmate candidate found, aborting');
        }
        return null;
      }

      _cachedSoulmateCandidate = candidate;
      // Invalidate decoy cache so fresh decoys are fetched.
      _cachedDecoys = null;

      final now = DateTime.now();
      final soulmateHash = await calculateSoulmateHash();

      final newState = SoulmateGameState(
        soulmateUid: candidate.id,
        gameUnlocked: true,
        guessed: false,
        correct: false,
        lastAttemptAt: null,
        cooldownUntil: null,          // No cooldown at cycle start.
        permanentlyRevealed: false,
        lastPlayedAt: current.lastPlayedAt,
        lastSoulmateHash: soulmateHash,
        attemptsUsed: 0,              // Reset for new cycle.
        cycleStartedAt: now,
        cycleId: current.cycleId + 1,
        lastRevealedSoulmateUid: current.lastRevealedSoulmateUid,
      );

      await _saveGameState(newState);

      if (kDebugMode) {
        debugPrint(
          '[SoulmateGuessService] _startNewCycle: New cycle started '
          '(soulmate=${candidate.id}, cycleId=${newState.cycleId})',
        );
      }
      return newState;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] _startNewCycle: Error: $e');
        debugPrint('[SoulmateGuessService] Stack trace: $stackTrace');
      }
      return null;
    }
  }

  // ── Public session API ────────────────────────────────────────────────────

  /// Get soulmate UID if one exists in the current game state.
  /// NOTE: Unlike the old implementation this does NOT suppress the UID after
  /// a correct guess — the UI layer decides what to display.
  Future<String?> getSoulmateUid() async {
    try {
      final state = await _loadGameState();
      return state.soulmateUid;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Error getting soulmate UID: $e');
      }
      return null;
    }
  }

  /// Initialize session tracking (call when navigating to game screen).
  void startSession() {
    _cachedSoulmateCandidate = null;
    _cachedDecoys = null;
    _cachedGameState = null;
    _alreadyChecked = false;
    _cachedEligibilityResult = null;
  }

  /// Check eligibility ONCE per session — prevents repeated Firestore reads.
  /// Returns cached result if already checked in this session.
  Future<bool> checkEligibilityOnce() async {
    if (_alreadyChecked && _cachedEligibilityResult != null) {
      return _cachedEligibilityResult!;
    }

    _alreadyChecked = true;
    if (kDebugMode) {
      debugPrint('[SoulmateGuessService] checkEligibilityOnce: Running eligibility check');
    }

    try {
      final result = await isEligible();
      _cachedEligibilityResult = result;
      return result;
    } catch (e) {
      _cachedEligibilityResult = false;
      return false;
    }
  }

  // ── Core eligibility ──────────────────────────────────────────────────────

  /// Check if the user can play the game right now.
  ///
  /// NEW cycle-based rules:
  /// 1. If cycle expired (>= 48 h since [cycleStartedAt]) → allow new game.
  /// 2. If currently in cooldown → deny (even premium users must wait).
  /// 3. Free users: deny if [attemptsUsed] >= 1 in the current cycle.
  /// 4. Premium users: always allow a retry (subject to guess balance).
  ///
  /// NOTE: [permanentlyRevealed] is intentionally ignored for eligibility.
  ///       Use [checkEligibilityOnce()] from UI screens.
  Future<bool> isEligible() async {
    try {
      SoulmateGameState gameState = await _loadGameState();

      // ── Rule 1: Start fresh if cycle expired ─────────────────────────────
      if (_isCycleExpired(gameState)) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] isEligible: Cycle expired, starting new cycle');
        }
        // _startNewCycle will find a soulmate; if it fails we gracefully deny.
        final newState = await _startNewCycle(gameState);
        if (newState == null) {
          if (kDebugMode) {
            debugPrint('[SoulmateGuessService] isEligible: New cycle could not start, denying');
          }
          return false;
        }
        gameState = newState;
        // Fresh cycle → always eligible.
        return true;
      }

      // ── Rule 2: Active cooldown blocks everyone ───────────────────────────
      if (_isInCooldown(gameState)) {
        if (kDebugMode) {
          debugPrint(
            '[SoulmateGuessService] isEligible: In cooldown until ${gameState.cooldownUntil}',
          );
        }
        return false;
      }

      // ── Ensure a soulmate exists for this cycle ───────────────────────────
      if (gameState.soulmateUid == null) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] isEligible: No soulmate UID stored, finding one');
        }
        final candidate = await _findSoulmateCandidate();
        if (candidate == null) {
          if (kDebugMode) {
            debugPrint('[SoulmateGuessService] isEligible: No candidate found, denying');
          }
          return false;
        }
        _cachedSoulmateCandidate = candidate;
        final now = DateTime.now();
        final hash = await calculateSoulmateHash();
        gameState = gameState.copyWith(
          soulmateUid: candidate.id,
          gameUnlocked: true,
          attemptsUsed: 0,
          cycleStartedAt: now,
          lastSoulmateHash: hash,
        );
        await _saveGameState(gameState);
        return true;
      }

      // ── Rule 3: Free users limited to 1 attempt per cycle ────────────────
      final isPremium = PremiumService.instance.isPremium;
      if (!isPremium && gameState.attemptsUsed >= 1) {
        if (kDebugMode) {
          debugPrint(
            '[SoulmateGuessService] isEligible: Free user has used '
            '${gameState.attemptsUsed} attempt(s) this cycle, denying',
          );
        }
        return false;
      }

      // ── Rule 4: Premium users always get a retry (if guess balance allows) ─
      if (isPremium && gameState.attemptsUsed >= 1) {
        final canRetry = PremiumService.instance.canUseExtraSoulmateGuess();
        if (!canRetry) {
          if (kDebugMode) {
            debugPrint('[SoulmateGuessService] isEligible: Premium user has no extra guesses left');
          }
          return false;
        }
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] isEligible: Premium user eligible for retry');
        }
      }

      // Verify stored soulmate still meets the compatibility threshold.
      final currentUid = _authService.currentUser?.uid;
      if (currentUid != null && gameState.soulmateUid != null) {
        try {
          final compatibility = await SoulmateService.getCompatibility(
            currentUid,
            gameState.soulmateUid!,
          );
          if (compatibility < _minCompatibilityThreshold) {
            // Soulmate no longer qualifies — find a replacement within same cycle.
            if (kDebugMode) {
              debugPrint(
                '[SoulmateGuessService] isEligible: Stored soulmate dropped below '
                '$_minCompatibilityThreshold%, replacing',
              );
            }
            final candidate = await _findSoulmateCandidate();
            if (candidate == null) return false;
            _cachedSoulmateCandidate = candidate;
            gameState = gameState.copyWith(soulmateUid: candidate.id);
            await _saveGameState(gameState);
          } else {
            // Load the profile into cache if not already there.
            if (_cachedSoulmateCandidate == null ||
                _cachedSoulmateCandidate!.id != gameState.soulmateUid) {
              try {
                final doc = await _db
                    .collection('users')
                    .doc(gameState.soulmateUid!)
                    .get();
                if (doc.exists) {
                  _cachedSoulmateCandidate =
                      _userService.documentToProfile(doc);
                }
              } catch (e) {
                if (kDebugMode) {
                  debugPrint(
                    '[SoulmateGuessService] isEligible: Error loading soulmate profile: $e',
                  );
                }
              }
            }
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint(
              '[SoulmateGuessService] isEligible: Error verifying stored soulmate: $e',
            );
          }
          // On error, fall through and allow the game — fail-safe.
        }
      }

      if (kDebugMode) {
        debugPrint(
          '[SoulmateGuessService] isEligible: Eligible '
          '(attemptsUsed=${gameState.attemptsUsed}, premium=$isPremium)',
        );
      }
      return true;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Error checking eligibility: $e');
        debugPrint('[SoulmateGuessService] Stack trace: $stackTrace');
      }
      return false;
    }
  }

  // ── Guess result handlers ─────────────────────────────────────────────────

  /// Handle a correct guess.
  ///
  /// NEW behaviour:
  /// - Mark guessed + correct.
  /// - Increment attemptsUsed.
  /// - Set cooldownUntil = now + 48 h (next cycle will start after cooldown).
  /// - Bump cycleId so the next check knows a new cycle began.
  /// - Do NOT set permanentlyRevealed — game loops forever.
  Future<void> handleCorrectGuess() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null || _cachedSoulmateCandidate == null) return;

      final gameState = await _loadGameState();
      final now = DateTime.now();
      final soulmateHash = await calculateSoulmateHash();

      final revealedUid = _cachedSoulmateCandidate!.id;
      final updated = gameState.copyWith(
        soulmateUid: revealedUid,
        gameUnlocked: true,
        guessed: true,
        correct: true,
        lastAttemptAt: now,
        lastPlayedAt: now,
        lastSoulmateHash: soulmateHash,
        attemptsUsed: gameState.attemptsUsed + 1,
        cooldownUntil: now.add(_cycleDuration),   // 48-h cooldown before next cycle.
        cycleStartedAt: now,
        cycleId: gameState.cycleId + 1,
        permanentlyRevealed: false,               // Never permanently locked.
        lastRevealedSoulmateUid: revealedUid,
      );

      await _saveGameState(updated);

      if (kDebugMode) {
        debugPrint(
          '[SoulmateGuessService] handleCorrectGuess: Saved correct guess '
          '(cycleId=${updated.cycleId}, cooldownUntil=${updated.cooldownUntil})',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Error handling correct guess: $e');
      }
    }
  }

  /// Handle a wrong guess.
  ///
  /// NEW behaviour:
  /// 1. Load current game state.
  /// 2. Free user with >= 1 attempt → set cooldownUntil = now + 48 h, return.
  /// 3. Premium user → consume a guess from their balance.
  /// 4. Increment attemptsUsed.
  /// 5. Save state WITHOUT ending the cycle (soulmate stays the same).
  Future<void> handleWrongGuess({BuildContext? context}) async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null || _cachedSoulmateCandidate == null) return;

      final gameState = await _loadGameState();
      final now = DateTime.now();
      final isPremium = PremiumService.instance.isPremium;

      // ── Free user: first wrong guess ends their turn for 48 h ────────────
      if (!isPremium) {
        if (kDebugMode) {
          debugPrint(
            '[SoulmateGuessService] handleWrongGuess: Free user exhausted attempts, '
            'setting 48-h cooldown',
          );
        }
        final updated = gameState.copyWith(
          lastAttemptAt: now,
          cooldownUntil: now.add(_cycleDuration),
          attemptsUsed: gameState.attemptsUsed + 1,
          guessed: false,
          correct: false,
        );
        await _saveGameState(updated);
        return;
      }

      // ── Premium user: verify and consume a guess ──────────────────────────
      if (isPremium) {
        final canUseExtraGuess = PremiumService.instance.canUseExtraSoulmateGuess();
        if (!canUseExtraGuess) {
          if (kDebugMode) {
            debugPrint(
              '[SoulmateGuessService] handleWrongGuess: Premium user has no extra guesses left',
            );
          }
          // No balance → treat like free user: cooldown.
          final updated = gameState.copyWith(
            lastAttemptAt: now,
            cooldownUntil: now.add(_cycleDuration),
            attemptsUsed: gameState.attemptsUsed + 1,
            guessed: false,
            correct: false,
          );
          await _saveGameState(updated);
          return;
        }
        await PremiumService.instance.consumeSoulmateGuess();
      }

      // ── Record the attempt (cycle continues) ─────────────────────────────
      final soulmateHash = await calculateSoulmateHash();
      final updated = gameState.copyWith(
        soulmateUid: _cachedSoulmateCandidate!.id,
        gameUnlocked: true,
        guessed: false,
        correct: false,
        lastAttemptAt: now,
        lastPlayedAt: now,
        lastSoulmateHash: soulmateHash,
        attemptsUsed: gameState.attemptsUsed + 1,
        // No cooldown change — premium user may attempt again.
      );
      await _saveGameState(updated);

      if (kDebugMode) {
        debugPrint(
          '[SoulmateGuessService] handleWrongGuess: Saved wrong guess '
          '(attemptsUsed=${updated.attemptsUsed}, premium=$isPremium)',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Error handling wrong guess: $e');
      }
    }
  }

  // ── Game data preparation ─────────────────────────────────────────────────

  /// Prepare game data: soulmate candidate + 0-4 decoys.
  /// Returns list of 5 profiles (soulmate at constant position, placeholders
  /// fill any missing decoy slots). Returns null only if soulmate cannot be found.
  ///
  /// NEW: Before preparing profiles, checks whether the cycle has expired and
  /// starts a new one if needed so the soulmate is always fresh.
  ///
  /// Parameters:
  /// - [destinyProfileId]: Optional profile ID from destiny popup.
  Future<List<AmityProfile>?> prepareGameData({String? destinyProfileId}) async {
    try {
      String? soulmateUid;
      AmityProfile? soulmateCandidate;

      // ── Step 1: Check cycle expiry BEFORE loading any profile ─────────────
      // (Skip if a specific destinyProfileId was provided — that overrides cycle logic.)
      if (destinyProfileId == null) {
        final currentState = await _loadGameState();
        if (_isCycleExpired(currentState)) {
          if (kDebugMode) {
            debugPrint('[SoulmateGuessService] prepareGameData: Cycle expired, starting new cycle');
          }
          final newState = await _startNewCycle(currentState);
          if (newState == null) {
            if (kDebugMode) {
              debugPrint('[SoulmateGuessService] prepareGameData: New cycle failed, aborting');
            }
            return null;
          }
          // _startNewCycle already populated _cachedSoulmateCandidate.
          soulmateCandidate = _cachedSoulmateCandidate;
          soulmateUid = newState.soulmateUid;
        }
      }

      // ── Step 2: Use destiny profile if provided ───────────────────────────
      if (destinyProfileId != null && soulmateUid == null) {
        try {
          final soulmateDoc =
              await _db.collection('users').doc(destinyProfileId).get();
          if (soulmateDoc.exists) {
            soulmateCandidate = _userService.documentToProfile(soulmateDoc);
            if (soulmateCandidate != null) {
              soulmateUid = destinyProfileId;
              _cachedSoulmateCandidate = soulmateCandidate;
              if (kDebugMode) {
                debugPrint(
                  '[SoulmateGuessService] prepareGameData: Using destiny profile: $destinyProfileId',
                );
              }
            }
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint(
              '[SoulmateGuessService] prepareGameData: Error loading destiny profile: $e',
            );
          }
          // Fall through to normal flow.
        }
      }

      // ── Step 3: Normal flow — use stored soulmate UID ────────────────────
      if (soulmateUid == null) {
        final gameState = await _loadGameState();
        soulmateUid = gameState.soulmateUid;

        if (soulmateUid == null) {
          // No soulmate stored and cycle not expired — find one now.
          soulmateCandidate = await _findSoulmateCandidate();
          if (soulmateCandidate == null) {
            if (kDebugMode) {
              debugPrint('[SoulmateGuessService] prepareGameData: No soulmate candidate found');
            }
            return null;
          }
          soulmateUid = soulmateCandidate.id;
          _cachedSoulmateCandidate = soulmateCandidate;
        } else {
          // Validate stored soulmate.
          final currentUid = _authService.currentUser?.uid;
          if (currentUid == null) return null;

          try {
            final soulmateDoc =
                await _db.collection('users').doc(soulmateUid).get();
            if (!soulmateDoc.exists) {
              if (kDebugMode) {
                debugPrint(
                  '[SoulmateGuessService] prepareGameData: Stored soulmate UID not found, finding new one',
                );
              }
              final newCandidate = await _findSoulmateCandidate();
              if (newCandidate == null) return null;
              soulmateUid = newCandidate.id;
              _cachedSoulmateCandidate = newCandidate;
            } else {
              _cachedSoulmateCandidate = _userService.documentToProfile(soulmateDoc);
              if (_cachedSoulmateCandidate == null) {
                if (kDebugMode) {
                  debugPrint(
                    '[SoulmateGuessService] prepareGameData: Failed to convert soulmate document',
                  );
                }
                return null;
              }

              // Verify compatibility threshold.
              try {
                final compatibility = await SoulmateService.getCompatibility(
                  currentUid,
                  soulmateUid,
                );
                if (compatibility < _minCompatibilityThreshold) {
                  if (kDebugMode) {
                    debugPrint(
                      '[SoulmateGuessService] prepareGameData: Stored soulmate below threshold, replacing',
                    );
                  }
                  final newCandidate = await _findSoulmateCandidate();
                  if (newCandidate == null) return null;
                  soulmateUid = newCandidate.id;
                  _cachedSoulmateCandidate = newCandidate;
                }
              } catch (e) {
                if (kDebugMode) {
                  debugPrint(
                    '[SoulmateGuessService] prepareGameData: Error checking compatibility: $e',
                  );
                }
                final newCandidate = await _findSoulmateCandidate();
                if (newCandidate == null) return null;
                soulmateUid = newCandidate.id;
                _cachedSoulmateCandidate = newCandidate;
              }
            }
          } catch (e) {
            if (kDebugMode) {
              debugPrint(
                '[SoulmateGuessService] prepareGameData: Error loading soulmate profile: $e',
              );
            }
            return null;
          }
        }
      }

      // ── Step 4: Fetch / reuse decoys (must all have photos) ───────────────
      if (_cachedSoulmateCandidate == null ||
          !_hasDisplayablePhoto(_cachedSoulmateCandidate!)) {
        if (kDebugMode) {
          debugPrint(
            '[SoulmateGuessService] prepareGameData: Soulmate has no photo',
          );
        }
        return null;
      }

      final needsFreshDecoys = _cachedDecoys == null ||
          _cachedDecoys!.length < 4 ||
          _cachedDecoys!.any((p) => !_hasDisplayablePhoto(p));
      if (needsFreshDecoys) {
        _cachedDecoys = await _getDecoys(soulmateUid!);
      }
      if (_cachedDecoys == null || _cachedDecoys!.length < 4) {
        if (kDebugMode) {
          debugPrint(
            '[SoulmateGuessService] prepareGameData: Not enough decoys with photos',
          );
        }
        return null;
      }

      // ── Step 5: Build 5-profile list with soulmate at constant position ───
      final soulmatePosition = _getSoulmatePosition(soulmateUid!);
      final allProfiles = <AmityProfile>[];
      int decoyIndex = 0;
      for (int i = 0; i < 5; i++) {
        if (i == soulmatePosition) {
          allProfiles.add(_cachedSoulmateCandidate!);
        } else {
          allProfiles.add(_cachedDecoys![decoyIndex]);
          decoyIndex++;
        }
      }

      if (allProfiles.any((p) => !_hasDisplayablePhoto(p))) {
        if (kDebugMode) {
          debugPrint(
            '[SoulmateGuessService] prepareGameData: Profile missing photo after assembly',
          );
        }
        _cachedDecoys = null;
        return null;
      }

      if (kDebugMode) {
        debugPrint(
          '[SoulmateGuessService] prepareGameData: Prepared 5 profiles '
          '(soulmate at position $soulmatePosition)',
        );
      }
      return allProfiles;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] prepareGameData: Unexpected error: $e');
        debugPrint('[SoulmateGuessService] Stack trace: $stackTrace');
      }
      _cachedSoulmateCandidate = null;
      _cachedDecoys = null;
      return null;
    }
  }

  // ── Soulmate hash ─────────────────────────────────────────────────────────

  /// Calculate hash of all eligible soulmates (>= 80% compatibility).
  /// Changes when a new soulmate appears or an existing one disappears.
  Future<String> calculateSoulmateHash() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return '';

      final userData = await _userService.getCurrentUserData();
      if (userData == null) return '';

      final currentGender = userData['gender']?.toString().toLowerCase() ?? '';
      if (currentGender.isEmpty) return '';

      List<AmityProfile> allProfiles;
      if (currentGender == 'female') {
        allProfiles = await _recommendationService.getAllVerifiedMales();
      } else {
        allProfiles = await _recommendationService.getVerifiedFemales();
      }

      final soulmateUids = <String>[];
      final checkLimit = allProfiles.length.clamp(0, 500);
      for (var i = 0; i < checkLimit; i++) {
        final profile = allProfiles[i];
        try {
          final compatibility = await SoulmateService.getCompatibility(
            currentUid,
            profile.id,
          );
          if (compatibility >= _minCompatibilityThreshold) {
            soulmateUids.add(profile.id);
          }
        } catch (_) {
          // Skip on error.
        }
      }

      soulmateUids.sort();
      return soulmateUids.join(',').hashCode.toString();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Error calculating soulmate hash: $e');
      }
      return '';
    }
  }

  // ── Internal candidate + decoy finders ───────────────────────────────────

  /// Find a soulmate candidate with >= 80% compatibility.
  /// Returns the BEST (highest compatibility) match.
  Future<AmityProfile?> _findSoulmateCandidate() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _findSoulmateCandidate: No current user');
        }
        return null;
      }

      final currentUserData = await _userService.getCurrentUserData();
      if (currentUserData == null) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _findSoulmateCandidate: Failed to get user data');
        }
        return null;
      }

      final currentGender =
          currentUserData['gender']?.toString().toLowerCase() ?? '';
      if (currentGender.isEmpty) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _findSoulmateCandidate: Gender not set');
        }
        return null;
      }

      List<AmityProfile> candidatePool;
      try {
        if (currentGender == 'female') {
          candidatePool = await _recommendationService.getAllVerifiedMales();
        } else {
          candidatePool = await _recommendationService.getVerifiedFemales();
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            '[SoulmateGuessService] _findSoulmateCandidate: Failed to fetch pool: $e',
          );
        }
        return null;
      }

      // Filter out only self — liked profiles are allowed.
      candidatePool =
          candidatePool.where((p) => p.id != currentUid).toList();

      if (candidatePool.isEmpty) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _findSoulmateCandidate: Empty pool after filter');
        }
        return null;
      }

      if (kDebugMode) {
        debugPrint(
          '[SoulmateGuessService] _findSoulmateCandidate: '
          'Checking ${candidatePool.length} candidates',
        );
      }

      final checkLimit = candidatePool.length.clamp(0, 500);
      final compatibilityChecks = <Future<MapEntry<AmityProfile, int>>>[];

      for (var i = 0; i < checkLimit; i++) {
        final profile = candidatePool[i];
        compatibilityChecks.add(
          SoulmateService.getCompatibility(currentUid, profile.id)
              .timeout(
                const Duration(seconds: 5),
                onTimeout: () {
                  if (kDebugMode) {
                    debugPrint(
                      '[SoulmateGuessService] _findSoulmateCandidate: '
                      'Timeout for ${profile.id}',
                    );
                  }
                  return 0;
                },
              )
              .then((c) => MapEntry(profile, c))
              .catchError((e) {
                if (kDebugMode) {
                  debugPrint(
                    '[SoulmateGuessService] _findSoulmateCandidate: '
                    'Error for ${profile.id}: $e',
                  );
                }
                return MapEntry(profile, 0);
              }),
        );
      }

      final results = await Future.wait(compatibilityChecks);

      final eligible = results
          .where((e) => e.value >= _minCompatibilityThreshold)
          .toList();

      if (eligible.isEmpty) {
        if (kDebugMode) {
          debugPrint(
            '[SoulmateGuessService] _findSoulmateCandidate: '
            'No candidate >= $_minCompatibilityThreshold%',
          );
        }
        return null;
      }

      eligible.sort((a, b) => b.value.compareTo(a.value));

      final gameState = await _loadGameState();
      final lastRevealedUid = gameState.lastRevealedSoulmateUid;
      if (lastRevealedUid != null && lastRevealedUid.isNotEmpty) {
        final withoutLastRevealed =
            eligible.where((e) => e.key.id != lastRevealedUid).toList();
        if (withoutLastRevealed.isNotEmpty) {
          final best = withoutLastRevealed.first;
          if (kDebugMode) {
            debugPrint(
              '[SoulmateGuessService] _findSoulmateCandidate: '
              'Best candidate ${best.key.id} at ${best.value}% '
              '(skipped last revealed $lastRevealedUid)',
            );
          }
          return best.key;
        }
        // Only one eligible soulmate — allow same user as graceful fallback.
        final fallback = eligible.firstWhere(
          (e) => e.key.id == lastRevealedUid,
          orElse: () => eligible.first,
        );
        if (kDebugMode) {
          debugPrint(
            '[SoulmateGuessService] _findSoulmateCandidate: '
            'Single eligible soulmate; fallback to ${fallback.key.id} '
            'at ${fallback.value}%',
          );
        }
        return fallback.key;
      }

      final best = eligible.first;
      if (kDebugMode) {
        debugPrint(
          '[SoulmateGuessService] _findSoulmateCandidate: '
          'Best candidate ${best.key.id} at ${best.value}%',
        );
      }
      return best.key;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] _findSoulmateCandidate: Unexpected error: $e');
        debugPrint('[SoulmateGuessService] Stack trace: $stackTrace');
      }
      return null;
    }
  }

  /// Get 0-4 decoy profiles (not soulmate, not already liked).
  Future<List<AmityProfile>> _getDecoys(String excludeId) async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _getDecoys: No current user');
        }
        return [];
      }

      final currentUserData = await _userService.getCurrentUserData();
      if (currentUserData == null) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _getDecoys: Failed to get user data');
        }
        return [];
      }

      final currentGender =
          currentUserData['gender']?.toString().toLowerCase() ?? '';
      if (currentGender.isEmpty) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _getDecoys: Gender not set');
        }
        return [];
      }

      List<AmityProfile> candidatePool;
      try {
        if (currentGender == 'female') {
          candidatePool = await _recommendationService.getAllVerifiedMales();
        } else {
          candidatePool = await _recommendationService.getVerifiedFemales();
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _getDecoys: Failed to fetch pool: $e');
        }
        return [];
      }

      final likedUserIds = <String>{};
      try {
        final likedSnapshot = await _db
            .collection('likes')
            .where('fromUid', isEqualTo: currentUid)
            .limit(500)
            .get();
        for (var doc in likedSnapshot.docs) {
          final toUid = doc.data()['toUid']?.toString();
          if (toUid != null) likedUserIds.add(toUid);
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            '[SoulmateGuessService] _getDecoys: Failed to fetch liked profiles, '
            'continuing without filter: $e',
          );
        }
      }

      candidatePool = candidatePool
          .where((p) =>
              p.id != currentUid &&
              p.id != excludeId &&
              !likedUserIds.contains(p.id) &&
              _hasDisplayablePhoto(p))
          .toList();

      if (candidatePool.isEmpty) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _getDecoys: Empty pool after filter');
        }
        return [];
      }

      candidatePool.shuffle(_random);
      final decoys = <AmityProfile>[];
      final usedIds = <String>{};
      for (final profile in candidatePool) {
        if (decoys.length >= 4) break;
        if (usedIds.add(profile.id)) {
          decoys.add(profile);
        }
      }

      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] _getDecoys: Found ${decoys.length} decoys');
      }
      return decoys;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] _getDecoys: Unexpected error: $e');
        debugPrint('[SoulmateGuessService] Stack trace: $stackTrace');
      }
      return [];
    }
  }

  // ── Utilities ─────────────────────────────────────────────────────────────

  /// Constant position for the soulmate card based on their UID hash (0-4).
  int _getSoulmatePosition(String soulmateUid) {
    return soulmateUid.hashCode.abs() % 5;
  }

  /// True when the profile has at least one HTTP(S) photo URL for the game UI.
  bool _hasDisplayablePhoto(AmityProfile profile) =>
      profile.primaryPhotoUrl.isNotEmpty;

  // ── Public query helpers (unchanged signatures) ───────────────────────────

  /// Returns true if the selected profile is the soulmate candidate.
  bool isCorrectGuess(AmityProfile selectedProfile) {
    return _cachedSoulmateCandidate?.id == selectedProfile.id;
  }

  /// Returns the cached soulmate candidate (populated after [prepareGameData]).
  AmityProfile? getSoulmateCandidate() => _cachedSoulmateCandidate;

  /// Reset session (useful for testing).
  void resetSession() => startSession();

  /// Global flag: true if the user can play right now.
  /// Uses [checkEligibilityOnce()] to prevent repeated Firestore reads.
  Future<bool> get gameAvailable async => checkEligibilityOnce();

  /// Equivalent to [gameAvailable] — kept for backward compatibility.
  Future<bool> isGamePrepared() async {
    try {
      return await checkEligibilityOnce();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] isGamePrepared: Error: $e');
      }
      return false;
    }
  }
}