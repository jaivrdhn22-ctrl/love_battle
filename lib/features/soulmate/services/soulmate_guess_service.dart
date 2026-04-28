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
  final bool permanentlyRevealed;
  final DateTime? lastPlayedAt;
  final String? lastSoulmateHash;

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
      if (lastPlayedAt != null) 'lastPlayedAt': Timestamp.fromDate(lastPlayedAt!),
      if (lastSoulmateHash != null) 'lastSoulmateHash': lastSoulmateHash,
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
  AmityProfile? _cachedSoulmateCandidate;
  List<AmityProfile>? _cachedDecoys;
  
  // Cache for game state to avoid repeated Firestore reads
  SoulmateGameState? _cachedGameState;
  
  // Protection flag to prevent repeated eligibility checks
  bool _alreadyChecked = false;
  bool? _cachedEligibilityResult;

  /// Minimum compatibility threshold for game eligibility
  static const int _minCompatibilityThreshold = 80;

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
    _cachedSoulmateCandidate = null;
    _cachedDecoys = null;
    // Clear cached game state to force refresh
    _cachedGameState = null;
    // Reset eligibility check flag for new session
    _alreadyChecked = false;
    _cachedEligibilityResult = null;
  }

  /// Check eligibility ONCE per session - prevents repeated execution
  /// This is the safe method that should be called from UI screens
  /// Returns cached result if already checked in this session
  Future<bool> checkEligibilityOnce() async {
    if (_alreadyChecked && _cachedEligibilityResult != null) {
      return _cachedEligibilityResult!;
    }
    
    _alreadyChecked = true;
    print("SOULMATE CHECK RUNNING ONCE");
    
    try {
      final result = await isEligible();
      _cachedEligibilityResult = result;
      return result;
    } catch (e) {
      _cachedEligibilityResult = false;
      return false;
    }
  }

  /// Check if user is eligible to play the game
  /// Returns true only if:
  /// - Compatibility >= 80% with at least one candidate
  /// - Game is not permanently revealed
  /// - Game has not been played for the current soulmate set
  /// 
  /// Error Handling:
  /// - Logs errors internally for debugging
  /// - Returns false on error (gracefully skips session)
  /// - Does NOT permanently disable game
  /// 
  /// NOTE: Use checkEligibilityOnce() from UI screens to prevent repeated execution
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

      // Calculate current soulmate hash (hash of all eligible soulmate UIDs)
      final currentSoulmateHash = await calculateSoulmateHash();
      
      // Check if game was already played for this soulmate set
      if (gameState.lastSoulmateHash != null && 
          gameState.lastSoulmateHash == currentSoulmateHash &&
          gameState.lastPlayedAt != null) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] Not eligible: Game already played for current soulmate set');
        }
        return false;
      }

      // Prefer stored soulmate UID to prevent filtering loops
      // Only find a new one if stored soulmate is invalid or doesn't exist
      AmityProfile? candidate;
      if (gameState.soulmateUid != null) {
        // Verify stored soulmate still exists and has >= 80% compatibility
        final currentUid = _authService.currentUser?.uid;
        if (currentUid != null) {
          try {
            final compatibility = await SoulmateService.getCompatibility(
              currentUid,
              gameState.soulmateUid!,
            );
            if (compatibility >= _minCompatibilityThreshold) {
              // Stored soulmate is still valid - use it
              try {
                final soulmateDoc = await _db.collection('users').doc(gameState.soulmateUid!).get();
                if (soulmateDoc.exists) {
                  candidate = _userService.documentToProfile(soulmateDoc);
                }
              } catch (e) {
                if (kDebugMode) {
                  debugPrint('[SoulmateGuessService] Error loading stored soulmate: $e');
                }
              }
            }
          } catch (e) {
            if (kDebugMode) {
              debugPrint('[SoulmateGuessService] Error checking stored soulmate compatibility: $e');
            }
          }
        }
      }

      // If stored soulmate is invalid or doesn't exist, find a new one
      if (candidate == null) {
        candidate = await _findSoulmateCandidate();
        if (candidate == null) {
          if (kDebugMode) {
            debugPrint('[SoulmateGuessService] Not eligible: No soulmate candidate found (>= 80% compatibility)');
          }
          return false;
        }
      }

      // Update game state if soulmate UID changed or is new
      if (gameState.soulmateUid != candidate.id) {
        await _saveGameState(SoulmateGameState(
          soulmateUid: candidate.id,
          gameUnlocked: true,
          guessed: false,
          correct: false,
          permanentlyRevealed: false,
          lastSoulmateHash: currentSoulmateHash,
        ));
      } else if (gameState.soulmateUid == null) {
        // First time finding soulmate, save it
        await _saveGameState(SoulmateGameState(
          soulmateUid: candidate.id,
          gameUnlocked: true,
          guessed: false,
          correct: false,
          permanentlyRevealed: false,
          lastSoulmateHash: currentSoulmateHash,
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

  /// Calculate hash of all eligible soulmates (>= 80% compatibility)
  /// This hash changes when a new soulmate appears or an existing one disappears
  Future<String> calculateSoulmateHash() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return '';

      final userData = await _userService.getCurrentUserData();
      if (userData == null) return '';

      final currentGender = userData['gender']?.toString().toLowerCase() ?? '';
      if (currentGender.isEmpty) return '';

      // Get all verified profiles of opposite gender
      List<AmityProfile> allProfiles;
      if (currentGender == 'female') {
        allProfiles = await _recommendationService.getAllVerifiedMales();
      } else {
        allProfiles = await _recommendationService.getVerifiedFemales();
      }

      // Find all soulmates (>= 80% compatibility)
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
          // Skip on error
        }
      }

      // Sort UIDs for consistent hashing
      soulmateUids.sort();
      
      // Create hash from sorted UIDs
      return soulmateUids.join(',').hashCode.toString();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Error calculating soulmate hash: $e');
      }
      return '';
    }
  }

  /// Find a soulmate candidate with >= 80% compatibility
  /// Returns the BEST (highest compatibility) soulmate, not first found
  /// Respects all current filters (gender, campus, verified, etc.)
  /// Does NOT filter out liked profiles - soulmates must always be findable regardless of swipes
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

      // Filter out only self - do NOT filter out liked profiles
      // Soulmates must always be findable regardless of swipes/likes
      candidatePool = candidatePool
          .where((profile) => profile.id != currentUid)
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

      // Check compatibility for each profile (limit to 500 for performance)
      final checkLimit = candidatePool.length.clamp(0, 500);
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

      // Find ALL profiles with >= 80% compatibility, then select BEST (highest compatibility)
      final eligibleSoulmates = <MapEntry<AmityProfile, int>>[];
      for (var entry in results) {
        if (entry.value >= _minCompatibilityThreshold) {
          eligibleSoulmates.add(entry);
        }
      }

      if (eligibleSoulmates.isEmpty) {
        if (kDebugMode) {
          debugPrint('[SoulmateGuessService] _findSoulmateCandidate: No candidate found with >= $_minCompatibilityThreshold% compatibility');
        }
        return null;
      }

      // Sort by compatibility descending and pick the BEST (highest) one
      eligibleSoulmates.sort((a, b) => b.value.compareTo(a.value));
      final bestSoulmate = eligibleSoulmates.first;

      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] _findSoulmateCandidate: Found best soulmate candidate (${bestSoulmate.key.id}) with ${bestSoulmate.value}% compatibility');
      }
      return bestSoulmate.key;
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

  /// Prepare game data: soulmate candidate + 0-4 decoys
  /// Returns list of 5 profiles (1 soulmate + 0-4 decoys + placeholders) with soulmate at constant position
  /// Decoys are optional - game can run with 0-3 decoys, missing slots filled with placeholders
  /// Returns null only if soulmate candidate cannot be found
  /// 
  /// Error Handling:
  /// - Logs errors internally for debugging
  /// - Returns null on error (gracefully skip session)
  /// - Does NOT crash or permanently disable game
  /// 
  /// Parameters:
  /// - [destinyProfileId]: Optional profile ID from destiny popup. If provided, uses this profile directly.
  Future<List<AmityProfile>?> prepareGameData({String? destinyProfileId}) async {
    try {
      String? soulmateUid;
      AmityProfile? soulmateCandidate;

      // If destinyProfileId is provided, use it directly (from destiny popup)
      if (destinyProfileId != null) {
        try {
          final soulmateDoc = await _db.collection('users').doc(destinyProfileId).get();
          if (soulmateDoc.exists) {
            soulmateCandidate = _userService.documentToProfile(soulmateDoc);
            if (soulmateCandidate != null) {
              soulmateUid = destinyProfileId;
              _cachedSoulmateCandidate = soulmateCandidate;
              if (kDebugMode) {
                debugPrint('[SoulmateGuessService] prepareGameData: Using destiny profile ID: $destinyProfileId');
              }
            }
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('[SoulmateGuessService] prepareGameData: Error loading destiny profile: $e');
          }
          // Fall through to normal flow if destiny profile fails to load
        }
      }

      // If no destiny profile or it failed to load, use normal flow
      if (soulmateUid == null) {
        // Load game state to get soulmate UID
        final gameState = await _loadGameState();
        soulmateUid = gameState.soulmateUid;

        // If no soulmate UID in state, find one
        if (soulmateUid == null) {
          soulmateCandidate = await _findSoulmateCandidate();
          if (soulmateCandidate == null) {
            if (kDebugMode) {
              debugPrint('[SoulmateGuessService] prepareGameData: Failed to find soulmate candidate');
            }
            return null;
          }
          soulmateUid = soulmateCandidate.id;
          _cachedSoulmateCandidate = soulmateCandidate;
        } else {
        // Load soulmate profile from stored UID and verify it still has >= 80% compatibility
        final currentUid = _authService.currentUser?.uid;
        if (currentUid == null) return null;

        try {
          final soulmateDoc = await _db.collection('users').doc(soulmateUid).get();
          if (!soulmateDoc.exists) {
            if (kDebugMode) {
              debugPrint('[SoulmateGuessService] prepareGameData: Stored soulmate UID not found in Firestore, finding new one');
            }
            // Stored soulmate doesn't exist - find a new one
            final soulmateCandidate = await _findSoulmateCandidate();
            if (soulmateCandidate == null) {
              return null;
            }
            soulmateUid = soulmateCandidate.id;
            _cachedSoulmateCandidate = soulmateCandidate;
          } else {
            _cachedSoulmateCandidate = _userService.documentToProfile(soulmateDoc);
            if (_cachedSoulmateCandidate == null) {
              if (kDebugMode) {
                debugPrint('[SoulmateGuessService] prepareGameData: Failed to convert soulmate document to profile');
              }
              return null;
            }
            
            // Verify stored soulmate still has >= 80% compatibility
            try {
              final compatibility = await SoulmateService.getCompatibility(
                currentUid,
                soulmateUid,
              );
              if (compatibility < _minCompatibilityThreshold) {
                if (kDebugMode) {
                  debugPrint('[SoulmateGuessService] prepareGameData: Stored soulmate no longer has >= 80% compatibility, finding new one');
                }
                // Stored soulmate no longer meets criteria - find a new one
                final soulmateCandidate = await _findSoulmateCandidate();
                if (soulmateCandidate == null) {
                  return null;
                }
                soulmateUid = soulmateCandidate.id;
                _cachedSoulmateCandidate = soulmateCandidate;
              }
            } catch (e) {
              if (kDebugMode) {
                debugPrint('[SoulmateGuessService] prepareGameData: Error checking stored soulmate compatibility: $e');
              }
              // On error, try to find a new soulmate
              final soulmateCandidate = await _findSoulmateCandidate();
              if (soulmateCandidate == null) {
                return null;
              }
              soulmateUid = soulmateCandidate.id;
              _cachedSoulmateCandidate = soulmateCandidate;
            }
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('[SoulmateGuessService] prepareGameData: Error loading soulmate profile: $e');
          }
          return null;
        }
      }
      }

      // Use cached decoys if available
      if (_cachedDecoys == null || _cachedDecoys!.length < 4) {
        // Get decoys (0-4 profiles with lower compatibility, not already liked)
        // Decoys are optional - game can run with 0-3 decoys
        final decoys = await _getDecoys(soulmateUid);
        
        // Cache decoys (take up to 4, but allow fewer)
        _cachedDecoys = decoys.take(4).toList();
      }

      // Get constant position for soulmate
      final soulmatePosition = _getSoulmatePosition(soulmateUid);

      // Create list with soulmate at constant position
      // Fill missing decoy slots with placeholders if needed
      final allProfiles = <AmityProfile>[];
      int decoyIndex = 0;
      for (int i = 0; i < 5; i++) {
        if (i == soulmatePosition) {
          allProfiles.add(_cachedSoulmateCandidate!);
        } else {
          if (decoyIndex < _cachedDecoys!.length) {
            allProfiles.add(_cachedDecoys![decoyIndex]);
            decoyIndex++;
          } else {
            // Fill missing decoy slot with placeholder
            allProfiles.add(_createPlaceholderProfile(decoyIndex));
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

  /// Get 0-4 decoy profiles (lower compatibility, not already liked)
  /// Decoys are optional - returns as many as available (0-4)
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

  /// Create a placeholder profile for missing decoy slots
  /// Placeholders are UI-only and will never match the soulmate
  AmityProfile _createPlaceholderProfile(int index) {
    return AmityProfile(
      id: 'placeholder_${DateTime.now().millisecondsSinceEpoch}_$index',
      name: 'Placeholder',
      branch: '',
      year: '',
      imageUrl: '',
      bio: '',
      photoUrls: const [],
      interests: const [],
      isRecommended: false,
      isSelf: false,
    );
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
      final soulmateHash = await calculateSoulmateHash();
      
      await _saveGameState(SoulmateGameState(
        soulmateUid: _cachedSoulmateCandidate!.id,
        gameUnlocked: true,
        guessed: true,
        correct: true,
        lastAttemptAt: now,
        lastPlayedAt: now,
        lastSoulmateHash: soulmateHash,
        permanentlyRevealed: true,
      ));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Error handling correct guess: $e');
      }
    }
  }

  /// Handle wrong guess - save state and lock game
  Future<void> handleWrongGuess({BuildContext? context}) async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null || _cachedSoulmateCandidate == null) {
        return;
      }

      final canUseExtraGuess = PremiumService.instance.canUseExtraSoulmateGuess();
      if (!canUseExtraGuess) {
        
        return; // 🔥 CRITICAL: stop execution
      }

      PremiumService.instance.consumeSoulmateGuess();

      final now = DateTime.now();
      final soulmateHash = await calculateSoulmateHash();

      await _saveGameState(SoulmateGameState(
        soulmateUid: _cachedSoulmateCandidate!.id,
        gameUnlocked: true,
        guessed: false, // Not guessed correctly
        correct: false,
        lastAttemptAt: now,
        lastPlayedAt: now,
        lastSoulmateHash: soulmateHash,
        permanentlyRevealed: false,
      ));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] Error handling wrong guess: $e');
      }
    }
  }

  /// Reset session (useful for testing)
  void resetSession() {
    startSession();
  }

  /// Global flag: gameAvailable
  /// Returns true only if all unlock conditions are fulfilled:
  /// - Soulmate candidate exists (>= 80% compatibility)
  /// - Game not permanently revealed
  /// - Game has not been played for current soulmate set
  /// 
  /// NOTE: Uses checkEligibilityOnce() to prevent repeated execution
  Future<bool> get gameAvailable async {
    // Evaluate eligibility once per session
    return await checkEligibilityOnce();
  }

  /// Check if game is truly prepared (can prepare 5 profiles)
  /// Returns true if prepareGameData can successfully return 5 profiles (with placeholders if needed)
  /// Decoys are optional, so this returns true if soulmate exists and game is eligible
  /// This is equivalent to gameAvailable since decoys no longer block game availability
  /// 
  /// NOTE: Uses checkEligibilityOnce() to prevent repeated execution
  Future<bool> isGamePrepared() async {
    try {
      // Game is prepared if soulmate exists and game is eligible
      // Decoys are optional and don't affect availability
      return await checkEligibilityOnce();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGuessService] isGamePrepared: Error checking game preparation: $e');
      }
      return false;
    }
  }
}

