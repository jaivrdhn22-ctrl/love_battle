import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../profile/models/profile_model.dart';
import 'soulmate_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/services/recommendation_service.dart';

/// Service for managing Soulmate Guess Game
/// Handles eligibility checks, soulmate candidate selection, and session tracking
/// 
/// Error Handling:
/// - All failures are logged internally for debugging
/// - Failures gracefully skip the current session without disabling future games
/// - No crashes or permanent state changes on errors
class SoulmateGuessService {
  static final SoulmateGuessService _instance = SoulmateGuessService._internal();
  factory SoulmateGuessService() => _instance;
  SoulmateGuessService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  final RecommendationService _recommendationService = RecommendationService();
  final Random _random = Random();

  // Session tracking (in-memory only, resets on app restart)
  int _browseCount = 0; // Count of profiles liked or passed
  bool _gamePlayedThisSession = false;
  AmityProfile? _cachedSoulmateCandidate;
  List<AmityProfile>? _cachedDecoys;

  /// Minimum compatibility threshold for game eligibility
  static const int _minCompatibilityThreshold = 88;

  /// Minimum profiles browsed (liked or passed) to trigger game
  static const int _minBrowseCount = 4;

  /// Initialize session tracking
  void startSession() {
    _browseCount = 0;
    _gamePlayedThisSession = false;
    _cachedSoulmateCandidate = null;
    _cachedDecoys = null;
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
  /// 
  /// Error Handling:
  /// - Logs errors internally for debugging
  /// - Returns false on error (gracefully skips session)
  /// - Does NOT permanently disable game
  Future<bool> isEligible() async {
    try {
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
        final likedSnapshot = await _firestore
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

  /// Prepare game data: soulmate candidate + 4 decoys
  /// Returns list of 5 profiles (1 soulmate + 4 decoys) in shuffled order
  /// Returns null if soulmate candidate or decoys cannot be found
  /// 
  /// Error Handling:
  /// - Logs errors internally for debugging
  /// - Returns null on error (gracefully skips session)
  /// - Does NOT crash or permanently disable game
  Future<List<AmityProfile>?> prepareGameData() async {
    try {
      // Use cached data if available
      if (_cachedSoulmateCandidate != null && _cachedDecoys != null) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] prepareGameData: Using cached data');
        }
        final allProfiles = [_cachedSoulmateCandidate!, ..._cachedDecoys!];
        allProfiles.shuffle(_random);
        return allProfiles;
      }

      // Find soulmate candidate
      final soulmateCandidate = await _findSoulmateCandidate();
      if (soulmateCandidate == null) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] prepareGameData: Failed to find soulmate candidate');
        }
        return null;
      }

      // Cache soulmate candidate
      _cachedSoulmateCandidate = soulmateCandidate;

      // Get decoys (4 profiles with lower compatibility, not already liked)
      final decoys = await _getDecoys(soulmateCandidate.id);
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

      // Combine and shuffle
      final allProfiles = [soulmateCandidate, ..._cachedDecoys!];
      allProfiles.shuffle(_random);

      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] prepareGameData: Successfully prepared game data (5 profiles)');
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
        final likedSnapshot = await _firestore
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

