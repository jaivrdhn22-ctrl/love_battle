import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../profile/models/profile_model.dart';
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
  final bool permanentlyRevealed;

  SoulmateGameState({
    this.soulmateUid,
    this.gameUnlocked = false,
    this.guessed = false,
    this.correct = false,
    this.lastAttemptAt,
    this.cooldownUntil,
    this.permanentlyRevealed = false,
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

    return SoulmateGameState(
      soulmateUid: data['soulmateUid']?.toString(),
      gameUnlocked: data['gameUnlocked'] == true,
      guessed: data['guessed'] == true,
      correct: data['correct'] == true,
      lastAttemptAt: lastAttemptAt,
      cooldownUntil: cooldownUntil,
      permanentlyRevealed: data['permanentlyRevealed'] == true,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      if (soulmateUid != null) 'soulmateUid': soulmateUid,
      'gameUnlocked': gameUnlocked,
      'guessed': guessed,
      'correct': correct,
      if (lastAttemptAt != null) 'lastAttemptAt': Timestamp.fromDate(lastAttemptAt!),
      if (cooldownUntil != null) 'cooldownUntil': Timestamp.fromDate(cooldownUntil!),
      'permanentlyRevealed': permanentlyRevealed,
    };
  }
}

/// Service for managing Soulmate Guess Game
/// Handles eligibility checks, soulmate candidate selection, and session tracking
/// 
/// Error Handling:
/// - All failures are logged internally for debugging
/// - Failures gracefully skip the current session without disabling future games
/// - No crashes or permanent state changes on errors
class SoulmateGuessService {
  // Safe singleton pattern - no factory recursion
  SoulmateGuessService._();
  static final SoulmateGuessService instance = SoulmateGuessService._();
  
  // Factory constructor returns the instance (safe, no recursion)
  factory SoulmateGuessService() => instance;
  
  // Static Firestore instance - created once, safe from recursion
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  
  // Lazy initialization - get instances only when needed, not in constructor
  // This prevents circular dependency with RecommendationService
  AuthService get _authService => AuthService();
  UserService get _userService => UserService();
  RecommendationService get _recommendationService => RecommendationService.instance;
  final Random _random = Random();

  // Session tracking (in-memory only, resets on app restart)
  int _browseCount = 0; // Count of profiles liked or passed
  bool _gamePlayedThisSession = false;
  AmityProfile? _cachedSoulmateCandidate;
  List<AmityProfile>? _cachedDecoys;
  
  // Cache for game state to avoid repeated Firestore reads
  SoulmateGameState? _cachedGameState;

  /// Minimum compatibility threshold for game eligibility
  static const int _minCompatibilityThreshold = 88;

  /// Minimum profiles browsed (liked or passed) to trigger game
  static const int _minBrowseCount = 4;

  /// Get Firestore reference for game state
  DocumentReference<Map<String, dynamic>> _getGameStateRef(String uid) {
    return _db.collection('users').doc(uid).collection('soulmateGame').doc('state');
  }

  /// Load game state from Firestore
  Future<SoulmateGameState> _loadGameState() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) {
        return SoulmateGameState();
      }

      // Return cached state if available
      if (_cachedGameState != null) {
        return _cachedGameState!;
      }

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

  /// Save game state to Firestore
  Future<void> _saveGameState(SoulmateGameState state) async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) {
        return;
      }

      await _getGameStateRef(currentUid).set(state.toFirestore(), SetOptions(merge: true));
      _cachedGameState = state;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Error saving game state: $e');
      }
    }
  }

  /// Get soulmate UID if exists and not permanently revealed
  Future<String?> getSoulmateUid() async {
    try {
      final state = await _loadGameState();
      if (state.permanentlyRevealed) {
        return null; // Soulmate is revealed, no longer hidden
      }
      return state.soulmateUid;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Error getting soulmate UID: $e');
      }
      return null;
    }
  }

  /// Initialize session tracking
  void startSession() {
    _browseCount = 0;
    _gamePlayedThisSession = false;
    _cachedSoulmateCandidate = null;
    _cachedDecoys = null;
    // Clear cached game state to force refresh
    _cachedGameState = null;
  }

  /// Record a browse action (like or pass)
  void recordBrowse() {
    _browseCount++;
  }

  /// Check if user is eligible to play the game
  /// Returns true only if:
  /// - Compatibility >= 88% with at least one candidate
  /// - User has browsed (liked or passed) at least 4 profiles in this session
  /// - Game hasn't been played this session
  /// - Game is not permanently revealed
  /// - Not in cooldown period
  /// 
  /// Error Handling:
  /// - Logs errors internally for debugging
  /// - Returns false on error (gracefully skips session)
  /// - Does NOT permanently disable game
  Future<bool> isEligible() async {
    try {
      // Load game state from Firestore
      final gameState = await _loadGameState();

      // Don't show if permanently revealed
      if (gameState.permanentlyRevealed) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] Not eligible: Soulmate already permanently revealed');
        }
        return false;
      }

      // Check if in cooldown period
      if (gameState.cooldownUntil != null) {
        final now = DateTime.now();
        if (now.isBefore(gameState.cooldownUntil!)) {
          if (kDebugMode) {
            debugPrint('[SoulmateGuessService] Not eligible: In cooldown period until ${gameState.cooldownUntil}');
          }
          return false;
        }
      }

      // Don't show if already played this session
      if (_gamePlayedThisSession) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] Not eligible: Game already played this session');
        }
        return false;
      }

      // Check browse count
      if (_browseCount < _minBrowseCount) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] Not eligible: Browse count ($_browseCount) < minimum ($_minBrowseCount)');
        }
        return false;
      }

      // Check if soulmate candidate exists (>= 88% compatibility)
      final candidate = await _findSoulmateCandidate();
      if (candidate == null) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] Not eligible: No soulmate candidate found (>= 88% compatibility)');
        }
        return false;
      }

      // If game state exists but soulmate UID doesn't match, update it
      if (gameState.soulmateUid != null && gameState.soulmateUid != candidate.id) {
        // Soulmate changed, update state
        await _saveGameState(SoulmateGameState(
          soulmateUid: candidate.id,
          gameUnlocked: true,
          guessed: false,
          correct: false,
          permanentlyRevealed: false,
        ));
      } else if (gameState.soulmateUid == null) {
        // First time finding soulmate, save it
        await _saveGameState(SoulmateGameState(
          soulmateUid: candidate.id,
          gameUnlocked: true,
          guessed: false,
          correct: false,
          permanentlyRevealed: false,
        ));
      }

      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Eligible: Found soulmate candidate (${candidate.id})');
      }
      return true;
    } catch (e, stackTrace) {
      // Fail-safe: gracefully skip this session without disabling future games
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Error checking eligibility: $e');
        debugPrint('[SoulmateGuessService] Stack trace: $stackTrace');
      }
      return false;
    }
  }

  /// Find a soulmate candidate with >= 88% compatibility
  /// Respects all current filters (gender, campus, verified, etc.)
  /// 
  /// Error Handling:
  /// - Logs errors internally for debugging
  /// - Returns null on error (gracefully skips session)
  /// - Does NOT crash or permanently disable game
  Future<AmityProfile?> _findSoulmateCandidate() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _findSoulmateCandidate: No current user');
        }
        return null;
      }

      // Get current user data to determine opposite gender
      final currentUserData = await _userService.getCurrentUserData();
      if (currentUserData == null) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _findSoulmateCandidate: Failed to get current user data');
        }
        return null;
      }

      final currentGender = currentUserData['gender']?.toString().toLowerCase() ?? '';
      if (currentGender.isEmpty) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _findSoulmateCandidate: User gender not set');
        }
        return null;
      }

      // Fetch verified profiles of opposite gender (respects filters)
      // Use same logic as recommendation service
      List<AmityProfile> candidatePool;
      try {
        if (currentGender == 'female') {
          // For female users, get verified males
          candidatePool = await _recommendationService.getAllVerifiedMales();
        } else {
          // For male users, get verified females
          candidatePool = await _recommendationService.getVerifiedFemales();
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _findSoulmateCandidate: Failed to fetch candidate pool: $e');
        }
        return null;
      }

      // Filter out already liked/passed profiles
      final likedUserIds = <String>{};
      try {
        final likedSnapshot = await _db
            .collection('likes')
            .where('fromUid', isEqualTo: currentUid)
            .limit(500)
            .get();
        for (var doc in likedSnapshot.docs) {
          final toUid = doc.data()['toUid']?.toString();
          if (toUid != null) {
            likedUserIds.add(toUid);
          }
        }
      } catch (e) {
        // Fail-safe: continue without liked filter if query fails
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _findSoulmateCandidate: Failed to fetch liked profiles, continuing without filter: $e');
        }
      }

      // Filter out liked profiles and self
      candidatePool = candidatePool
          .where((profile) => profile.id != currentUid && !likedUserIds.contains(profile.id))
          .toList();

      if (candidatePool.isEmpty) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _findSoulmateCandidate: No candidates in pool after filtering');
        }
        return null;
      }

      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] _findSoulmateCandidate: Checking compatibility for ${candidatePool.length} candidates');
      }

      // Check compatibility for each profile (limit to first 50 for performance)
      final checkLimit = candidatePool.length.clamp(0, 50);
      final compatibilityChecks = <Future<MapEntry<AmityProfile, int>>>[];

      for (var i = 0; i < checkLimit; i++) {
        final profile = candidatePool[i];
        compatibilityChecks.add(
          SoulmateService.getCompatibility(currentUid, profile.id)
              .timeout(const Duration(seconds: 5), onTimeout: () {
                if (kDebugMode) {
                  debugPrint('[SoulmateGuessService] _findSoulmateCandidate: Compatibility check timeout for ${profile.id}');
                }
                return 0;
              })
              .then((compatibility) => MapEntry(profile, compatibility))
              .catchError((e) {
                if (kDebugMode) {
                  debugPrint('[SoulmateGuessService] _findSoulmateCandidate: Compatibility check error for ${profile.id}: $e');
                }
                return MapEntry(profile, 0);
              }),
        );
      }

      // Wait for all compatibility checks
      final results = await Future.wait(compatibilityChecks);

      // Find first profile with >= 88% compatibility
      for (var entry in results) {
        if (entry.value >= _minCompatibilityThreshold) {
          if (kDebugMode) {
            debugPrint('[SoulmateGuessService] _findSoulmateCandidate: Found soulmate candidate (${entry.key.id}) with ${entry.value}% compatibility');
          }
          return entry.key;
        }
      }

      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] _findSoulmateCandidate: No candidate found with >= $_minCompatibilityThreshold% compatibility');
      }
      return null;
    } catch (e, stackTrace) {
      // Fail-safe: return null on any error (gracefully skip session)
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] _findSoulmateCandidate: Unexpected error: $e');
        debugPrint('[SoulmateGuessService] Stack trace: $stackTrace');
      }
      return null;
    }
  }

  /// Get constant position for soulmate based on UID hash
  /// This ensures the soulmate position remains the same across game sessions
  int _getSoulmatePosition(String soulmateUid) {
    // Use hash of UID to get consistent position (0-4)
    final hash = soulmateUid.hashCode;
    return hash.abs() % 5;
  }

  /// Prepare game data: soulmate candidate + 4 decoys
  /// Returns list of 5 profiles (1 soulmate + 4 decoys) with soulmate at constant position
  /// Returns null if soulmate candidate or decoys cannot be found
  /// 
  /// Error Handling:
  /// - Logs errors internally for debugging
  /// - Returns null on error (gracefully skip session)
  /// - Does NOT crash or permanently disable game
  Future<List<AmityProfile>?> prepareGameData() async {
    try {
      // Load game state to get soulmate UID
      final gameState = await _loadGameState();
      String? soulmateUid = gameState.soulmateUid;

      // If no soulmate UID in state, find one
      if (soulmateUid == null) {
        final soulmateCandidate = await _findSoulmateCandidate();
        if (soulmateCandidate == null) {
          if (kDebugMode) {
            debugPrint('[SoulmateGuessService] prepareGameData: Failed to find soulmate candidate');
          }
          return null;
        }
        soulmateUid = soulmateCandidate.id;
        _cachedSoulmateCandidate = soulmateCandidate;
      } else {
        // Load soulmate profile from UID
        final currentUid = _authService.currentUser?.uid;
        if (currentUid == null) return null;

        try {
          final soulmateDoc = await _db.collection('users').doc(soulmateUid).get();
          if (!soulmateDoc.exists) {
            if (kDebugMode) {
              debugPrint('[SoulmateGuessService] prepareGameData: Soulmate UID not found in Firestore');
            }
            return null;
          }
          _cachedSoulmateCandidate = _userService.documentToProfile(soulmateDoc);
          if (_cachedSoulmateCandidate == null) {
            if (kDebugMode) {
              debugPrint('[SoulmateGuessService] prepareGameData: Failed to convert soulmate document to profile');
            }
            return null;
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('[SoulmateGuessService] prepareGameData: Error loading soulmate profile: $e');
          }
          return null;
        }
      }

      // Use cached decoys if available
      if (_cachedDecoys == null || _cachedDecoys!.length < 4) {
        // Get decoys (4 profiles with lower compatibility, not already liked)
        final decoys = await _getDecoys(soulmateUid);
        if (decoys.length < 4) {
          // Not enough decoys - game cannot be played
          if (kDebugMode) {
            debugPrint('[SoulmateGuessService] prepareGameData: Not enough decoys (${decoys.length} < 4)');
          }
          // Clear cache so next attempt will try again
          _cachedSoulmateCandidate = null;
          _cachedDecoys = null;
          return null;
        }

        // Cache decoys
        _cachedDecoys = decoys.take(4).toList();
      }

      // Get constant position for soulmate
      final soulmatePosition = _getSoulmatePosition(soulmateUid);

      // Create list with soulmate at constant position
      final allProfiles = <AmityProfile>[];
      int decoyIndex = 0;
      for (int i = 0; i < 5; i++) {
        if (i == soulmatePosition) {
          allProfiles.add(_cachedSoulmateCandidate!);
        } else {
          if (decoyIndex < _cachedDecoys!.length) {
            allProfiles.add(_cachedDecoys![decoyIndex]);
            decoyIndex++;
          }
        }
      }

      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] prepareGameData: Successfully prepared game data (5 profiles, soulmate at position $soulmatePosition)');
      }
      return allProfiles;
    } catch (e, stackTrace) {
      // Fail-safe: return null on error (gracefully skip session)
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] prepareGameData: Unexpected error: $e');
        debugPrint('[SoulmateGuessService] Stack trace: $stackTrace');
      }
      // Clear cache on error so next attempt will try again
      _cachedSoulmateCandidate = null;
      _cachedDecoys = null;
      return null;
    }
  }

  /// Get 4 decoy profiles (lower compatibility, not already liked)
  /// 
  /// Error Handling:
  /// - Logs errors internally for debugging
  /// - Returns empty list on error (gracefully skips session)
  /// - Does NOT crash or permanently disable game
  Future<List<AmityProfile>> _getDecoys(String excludeId) async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _getDecoys: No current user');
        }
        return [];
      }

      // Get current user data to determine opposite gender
      final currentUserData = await _userService.getCurrentUserData();
      if (currentUserData == null) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _getDecoys: Failed to get current user data');
        }
        return [];
      }

      final currentGender = currentUserData['gender']?.toString().toLowerCase() ?? '';
      if (currentGender.isEmpty) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _getDecoys: User gender not set');
        }
        return [];
      }

      // Fetch verified profiles of opposite gender
      List<AmityProfile> candidatePool;
      try {
        if (currentGender == 'female') {
          candidatePool = await _recommendationService.getAllVerifiedMales();
        } else {
          candidatePool = await _recommendationService.getVerifiedFemales();
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _getDecoys: Failed to fetch candidate pool: $e');
        }
        return [];
      }

      // Filter out self, soulmate candidate, and already liked profiles
      final likedUserIds = <String>{};
      try {
        final likedSnapshot = await _db
            .collection('likes')
            .where('fromUid', isEqualTo: currentUid)
            .limit(500)
            .get();
        for (var doc in likedSnapshot.docs) {
          final toUid = doc.data()['toUid']?.toString();
          if (toUid != null) {
            likedUserIds.add(toUid);
          }
        }
      } catch (e) {
        // Fail-safe: continue without liked filter
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _getDecoys: Failed to fetch liked profiles, continuing without filter: $e');
        }
      }

      candidatePool = candidatePool
          .where((profile) =>
              profile.id != currentUid &&
              profile.id != excludeId &&
              !likedUserIds.contains(profile.id))
          .toList();

      if (candidatePool.isEmpty) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _getDecoys: No candidates in pool after filtering');
        }
        return [];
      }

      // Shuffle and take first 4 (they'll have varying compatibility)
      candidatePool.shuffle(_random);
      final decoys = candidatePool.take(4).toList();
      
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] _getDecoys: Found ${decoys.length} decoys');
      }
      return decoys;
    } catch (e, stackTrace) {
      // Fail-safe: return empty list on error (gracefully skip session)
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] _getDecoys: Unexpected error: $e');
        debugPrint('[SoulmateGuessService] Stack trace: $stackTrace');
      }
      return [];
    }
  }

  /// Check if selected profile is the soulmate candidate
  bool isCorrectGuess(AmityProfile selectedProfile) {
    return _cachedSoulmateCandidate?.id == selectedProfile.id;
  }

  /// Get the soulmate candidate (after game is played)
  AmityProfile? getSoulmateCandidate() {
    return _cachedSoulmateCandidate;
  }

  /// Handle correct guess - save state and mark as permanently revealed
  Future<void> handleCorrectGuess() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null || _cachedSoulmateCandidate == null) {
        return;
      }

      final now = DateTime.now();
      await _saveGameState(SoulmateGameState(
        soulmateUid: _cachedSoulmateCandidate!.id,
        gameUnlocked: true,
        guessed: true,
        correct: true,
        lastAttemptAt: now,
        permanentlyRevealed: true,
      ));

      _gamePlayedThisSession = true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Error handling correct guess: $e');
      }
    }
  }

  /// Handle wrong guess - save state with cooldown
  Future<void> handleWrongGuess() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null || _cachedSoulmateCandidate == null) {
        return;
      }

      final now = DateTime.now();
      final cooldownUntil = now.add(const Duration(hours: 24));

      await _saveGameState(SoulmateGameState(
        soulmateUid: _cachedSoulmateCandidate!.id,
        gameUnlocked: true,
        guessed: false, // Not guessed correctly
        correct: false,
        lastAttemptAt: now,
        cooldownUntil: cooldownUntil,
        permanentlyRevealed: false,
      ));

      _gamePlayedThisSession = true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Error handling wrong guess: $e');
      }
    }
  }

  /// Mark game as played for this session
  void markGameAsPlayed() {
    _gamePlayedThisSession = true;
  }

  /// Get current browse count (for debugging/testing)
  int get browseCount => _browseCount;

  /// Reset session (useful for testing)
  void resetSession() {
    startSession();
  }
}

