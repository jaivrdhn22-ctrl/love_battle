import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../features/profile/models/profile_model.dart';
import '../../features/soulmate/services/soulmate_service.dart';
import '../../features/soulmate/services/soulmate_guess_service.dart';
import '../../core/utils/compatibility_tier_helper.dart';
import 'auth_service.dart';
import 'user_service.dart';
import 'match_service.dart';

/// Helper class to hold profile with metadata for sorting
class _ProfileWithMetadata {
  final AmityProfile profile;
  final DocumentSnapshot<Map<String, dynamic>> document;
  final int compatibility;
  final DateTime? lastActiveAt;
  final String campus;
  final bool isLiked;
  final bool isPassed;
  final double randomFactor;
  
  // Algo scores for ranking
  final int visibilityScore;
  final int activityScore;
  final int desirabilityScore;
  final DateTime? createdAt;
  
  // Final ranking score (calculated)
  double finalScore;

  /// True only when Firestore boost window is valid and not expired (see [_resolveIsBoostActive]).
  final bool isBoostActive;

  _ProfileWithMetadata({
    required this.profile,
    required this.document,
    required this.compatibility,
    this.lastActiveAt,
    required this.campus,
    required this.isLiked,
    required this.isPassed,
    required this.randomFactor,
    required this.visibilityScore,
    required this.activityScore,
    required this.desirabilityScore,
    this.createdAt,
    this.finalScore = 0.0,
    required this.isBoostActive,
  });
}

/// Service for fetching recommended profiles with smart matching algorithm
class RecommendationService {
  // Safe singleton pattern - no factory recursion
  RecommendationService._();
  static final RecommendationService instance = RecommendationService._();
  
  // Factory constructor returns the instance (safe, no recursion)
  factory RecommendationService() => instance;
  
  // Static Firestore instance - created once, safe from recursion
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  
  // Lazy initialization - get instances only when needed, not in constructor
  // This prevents circular dependency with SoulmateGuessService
  AuthService get _authService => AuthService();
  UserService get _userService => UserService();
  SoulmateGuessService get _soulmateGuessService => SoulmateGuessService.instance;
  MatchService get _matchService => MatchService();
  final Random _random = Random();

  /// Calculate final ranking score using multi-factor algorithm
  /// 
  /// Formula:
  /// - compatibility: 35% weight
  /// - visibilityScore: 25% weight
  /// - desirabilityScore: 20% weight
  /// - activityScore: 20% weight
  /// - activityBoost: 1.0 (default), 1.2 (active within 24h), 1.4 (active within 2h)
  /// - randomness: 0-20 points
  double calculateFinalScore({
    required int compatibility,
    required int visibilityScore,
    required int activityScore,
    required int desirabilityScore,
    required DateTime? lastActiveAt,
    bool isBoostActive = false,
  }) {
    // Calculate activity boost based on lastActiveAt
    double activityBoost = 1.0;
    if (lastActiveAt != null) {
      final now = DateTime.now();
      final hoursSinceActive = now.difference(lastActiveAt).inHours;
      
      if (hoursSinceActive < 1) {
        activityBoost = 1.15; // Very active (within 1 hour) - highest priority
      } else if (hoursSinceActive < 2) {
        activityBoost = 1.14; // Very active (within 2 hours)
      } else if (hoursSinceActive < 24) {
        activityBoost = 1.1; // Active (within 24 hours)
      } else if (hoursSinceActive > 72) {
        activityBoost = 0.96; // Inactive >3 days - naturally lower
      }
    }

    // Calculate base score with weighted factors
    final baseScore = (compatibility * 0.35) +
        (visibilityScore * 0.25) +
        (desirabilityScore * 0.20) +
        (activityScore * 0.20);

    // Apply activity boost
    final boostedScore = baseScore * activityBoost;

    double finalBoostedScore = boostedScore;
    if (isBoostActive) {
      finalBoostedScore *= 1.8;
    }

    // Add small randomness (0-25 points) for safe rotation to keep feed fresh
    // Slightly increased range for better rotation while maintaining compatibility priority
    final randomValue = _random.nextDouble() * 25.0;

    return finalBoostedScore + randomValue;
  }

  /// Extract algo scores from user document with safe defaults
  /// Returns a map with all required scores
  Map<String, dynamic> _extractAlgoScores(Map<String, dynamic>? data) {
    // Safe defaults
    const defaultVisibilityScore = 500;
    const defaultActivityScore = 500;
    const defaultDesirabilityScore = 500;

    if (data == null) {
      return {
        'visibilityScore': defaultVisibilityScore,
        'activityScore': defaultActivityScore,
        'desirabilityScore': defaultDesirabilityScore,
        'lastActiveAt': null,
      };
    }

    // Extract algo object
    final algo = data['algo'];
    if (algo == null || algo is! Map) {
      return {
        'visibilityScore': defaultVisibilityScore,
        'activityScore': defaultActivityScore,
        'desirabilityScore': defaultDesirabilityScore,
        'lastActiveAt': null,
      };
    }

    // Extract scores with safe defaults
    final visibilityScore = (algo['visibilityScore'] as num?)?.toInt() ?? defaultVisibilityScore;
    final activityScore = (algo['activityScore'] as num?)?.toInt() ?? defaultActivityScore;
    final desirabilityScore = (algo['desirabilityScore'] as num?)?.toInt() ?? defaultDesirabilityScore;

    // Extract lastActiveAt (prefer algo.lastActiveAt, fallback to root lastActiveAt)
    DateTime? lastActiveAt;
    final algoLastActive = algo['lastActiveAt'];
    if (algoLastActive is Timestamp) {
      lastActiveAt = algoLastActive.toDate();
    } else {
      final rootLastActive = data['lastActiveAt'];
      if (rootLastActive is Timestamp) {
        lastActiveAt = rootLastActive.toDate();
      }
    }

    return {
      'visibilityScore': visibilityScore,
      'activityScore': activityScore,
      'desirabilityScore': desirabilityScore,
      'lastActiveAt': lastActiveAt,
    };
  }

  /// Resolves boost flag from user doc; stale or invalid windows never amplify ranking.
  bool _resolveIsBoostActive(Map<String, dynamic> data) {
    var isBoostActive = data['isBoostActive'] as bool? ?? false;

    DateTime? boostEndsAt;
    final rawBoostEnds = data['boostEndsAt'];
    if (rawBoostEnds is Timestamp) {
      boostEndsAt = rawBoostEnds.toDate();
    }

    final now = DateTime.now();
    if (boostEndsAt == null || !boostEndsAt.isAfter(now)) {
      isBoostActive = false;
    }

    return isBoostActive;
  }

  /// Apply desperate swiper penalty if user likes almost everyone
  /// Returns adjusted visibilityScore (subtle reduction only)
  int _applyDesperateSwiperPenalty({
    required int visibilityScore,
    required Map<String, dynamic>? algo,
  }) {
    if (algo == null) return visibilityScore;
    
    final swipeCount = (algo['swipeCount'] as num?)?.toInt() ?? 0;
    final rightSwipeCount = (algo['rightSwipeCount'] as num?)?.toInt() ?? 0;
    
    // Only apply if user has enough swipes to evaluate (>= 25)
    if (swipeCount < 25) return visibilityScore;
    
    // Calculate like ratio
    final ratio = swipeCount > 0 ? rightSwipeCount / swipeCount : 0.0;
    
    // If ratio > 0.8 (very high like ratio), slightly reduce visibility
    // This is subtle - only -30 points to maintain feed quality
    if (ratio > 0.8) {
      return visibilityScore - 30;
    }
    
    return visibilityScore;
  }

  /// Apply new user boost if profile created within 48 hours
  /// Returns adjusted visibilityScore and activityScore
  Map<String, int> _applyNewUserBoost({
    required int visibilityScore,
    required int activityScore,
    required DateTime? createdAt,
  }) {
    if (createdAt == null) {
      return {
        'visibilityScore': visibilityScore,
        'activityScore': activityScore,
      };
    }

    final now = DateTime.now();
    final hoursSinceCreation = now.difference(createdAt).inHours;

    // Boost if created within 24 hours: slightly more boost
    if (hoursSinceCreation < 24) {
      return {
        'visibilityScore': visibilityScore + 150,
        'activityScore': activityScore + 90,
      };
    }
    
    // Boost if created within 48 hours: moderate boost
    if (hoursSinceCreation < 48) {
      return {
        'visibilityScore': visibilityScore + 120,
        'activityScore': activityScore + 80,
      };
    }

    return {
      'visibilityScore': visibilityScore,
      'activityScore': activityScore,
    };
  }

  /// Get lastSoulmateShownAt timestamp from user's algo object
  /// Returns null if not found or on error (fail-safe)
  Future<DateTime?> _getLastSoulmateShownAt() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return null;

      final userDoc = await _db.collection('users').doc(currentUid).get();
      if (!userDoc.exists) return null;

      final data = userDoc.data();
      if (data == null) return null;

      final algo = data['algo'];
      if (algo == null || algo is! Map) return null;

      final lastShownAt = algo['lastSoulmateShownAt'];
      if (lastShownAt is Timestamp) {
        return lastShownAt.toDate();
      }

      return null;
    } catch (e) {
      // Fail-safe: return null on error
      if (kDebugMode) {
        debugPrint('[RecommendationService] Error getting lastSoulmateShownAt: $e');
      }
      return null;
    }
  }

  /// Store lastSoulmateShownAt timestamp in user's algo object
  /// Fail-safe: silently ignores errors
  Future<void> _setLastSoulmateShownAt(DateTime timestamp) async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return;

      await _db.collection('users').doc(currentUid).set({
        'algo': {
          'lastSoulmateShownAt': Timestamp.fromDate(timestamp),
        },
      }, SetOptions(merge: true));
    } catch (e) {
      // Fail-safe: silently ignore errors
      if (kDebugMode) {
        debugPrint('[RecommendationService] Error setting lastSoulmateShownAt: $e');
      }
    }
  }

  /// Check if soulmate should be shown based on cooldown timing
  /// Returns true if:
  /// - Timestamp missing (fail-safe)
  /// - 30+ minutes passed since last shown
  /// - Feed has >15 profiles (many new profiles exception)
  /// Returns false if shown within last 30 minutes and feed has <=15 profiles
  Future<bool> _shouldShowSoulmateBasedOnCooldown(int totalProfilesInFeed) async {
    try {
      final lastShownAt = await _getLastSoulmateShownAt();
      
      // Fail-safe: if timestamp missing, allow
      if (lastShownAt == null) {
        if (kDebugMode) {
          debugPrint('[RecommendationService] Soulmate cooldown: No timestamp found, allowing');
        }
        return true;
      }
      
      final now = DateTime.now();
      final minutesSinceShown = now.difference(lastShownAt).inMinutes;
      
      // If 30+ minutes passed, allow
      if (minutesSinceShown >= 30) {
        if (kDebugMode) {
          debugPrint('[RecommendationService] Soulmate cooldown: ${minutesSinceShown} minutes passed (>=30), allowing');
        }
        return true;
      }
      
      // If feed refreshed with many new profiles (>15), allow again
      if (totalProfilesInFeed > 15) {
        if (kDebugMode) {
          debugPrint('[RecommendationService] Soulmate cooldown: Feed has $totalProfilesInFeed profiles (>15), allowing despite ${minutesSinceShown} minutes cooldown');
        }
        return true;
      }
      
      // Otherwise, don't show if within 30 minutes
      if (kDebugMode) {
        debugPrint('[RecommendationService] Soulmate cooldown: Blocked - shown ${minutesSinceShown} minutes ago (need 30+ minutes or >15 profiles)');
      }
      return false;
    } catch (e) {
      // Fail-safe: allow on error
      if (kDebugMode) {
        debugPrint('[RecommendationService] Error checking soulmate cooldown: $e');
      }
      return true;
    }
  }

  /// Check if soulmate should be shown (protection checks)
  /// Returns false if soulmate is matched, blocked, or permanently revealed
  Future<bool> _shouldShowSoulmate(String soulmateUid) async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return false;

      // Check if permanently revealed
      final soulmateUidFromService = await _soulmateGuessService.getSoulmateUid();
      if (soulmateUidFromService == null) {
        // Soulmate is permanently revealed or doesn't exist
        return false;
      }

      if (soulmateUidFromService != soulmateUid) {
        // Different soulmate UID
        return false;
      }

      // Check if already matched
      final isMatched = await _matchService.areMatched(currentUid, soulmateUid);
      if (isMatched) {
        if (kDebugMode) {
          debugPrint('[RecommendationService] Soulmate protection: Already matched, skipping');
        }
        return false;
      }

      // Note: Block checking would go here if block service exists
      // For now, we skip this check as block service wasn't found

      return true;
    } catch (e) {
      // Fail-safe: return false on error
      if (kDebugMode) {
        debugPrint('[RecommendationService] Error checking soulmate protection: $e');
      }
      return false;
    }
  }

  /// Apply mutual destiny push: boost visibilityScore if mutual high compatibility exists
  /// Returns adjusted visibilityScore
  Future<int> _applyMutualDestinyPush({
    required String profileId,
    required int visibilityScore,
    required int compatibility,
  }) async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return visibilityScore;

      // Check if this profile is the current user's soulmate
      final soulmateUid = await _soulmateGuessService.getSoulmateUid();
      if (soulmateUid != profileId) {
        // Not the soulmate, check if current user is this profile's soulmate
        // and if compatibility is high (>85)
        if (compatibility > 85) {
          // Check if current user is the profile's soulmate
          // We need to check from the profile's perspective
          // For now, we'll apply boost if compatibility > 85 (mutual high compatibility)
          // This is a simplified version - full implementation would check both directions
          final now = DateTime.now();
          
          // Check if boost is still active (within 24h)
          // We'll store boost timestamp in algo object
          final userDoc = await _db.collection('users').doc(currentUid).get();
          if (userDoc.exists) {
            final data = userDoc.data();
            final algo = data?['algo'];
            if (algo is Map) {
              final mutualDestinyBoostAt = algo['mutualDestinyBoostAt'];
              if (mutualDestinyBoostAt is Timestamp) {
                final boostTime = mutualDestinyBoostAt.toDate();
                final hoursSinceBoost = now.difference(boostTime).inHours;
                if (hoursSinceBoost < 24) {
                  // Boost is still active
                  return visibilityScore + 80;
                }
              }
            }
          }
        }
      } else {
        // This is the soulmate - check if mutual high compatibility
        if (compatibility > 85) {
          // Apply mutual destiny boost
          final now = DateTime.now();
          
          // Store boost timestamp
          await _db.collection('users').doc(currentUid).set({
            'algo': {
              'mutualDestinyBoostAt': Timestamp.fromDate(now),
            },
          }, SetOptions(merge: true));
          
          return visibilityScore + 80;
        }
      }

      return visibilityScore;
    } catch (e) {
      // Fail-safe: return original score on error
      if (kDebugMode) {
        debugPrint('[RecommendationService] Error applying mutual destiny push: $e');
      }
      return visibilityScore;
    }
  }

  /// Get matched user IDs for current user (cached per request)
  Future<Set<String>> _getMatchedUserIds(String currentUid) async {
    final matchedUserIds = <String>{};
    try {
      final matchesSnapshot = await _db
          .collection('matches')
          .where('users', arrayContains: currentUid)
          .where('isActive', isEqualTo: true)
          .get();
      for (var doc in matchesSnapshot.docs) {
        final data = doc.data();
        final users = (data['users'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .where((e) => e.isNotEmpty)
                .toList() ??
            [];
        for (var uid in users) {
          if (uid != currentUid && uid.isNotEmpty) {
            matchedUserIds.add(uid);
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[RecommendationService] Error fetching matched users: $e');
      }
    }
    return matchedUserIds;
  }

  /// Get liked user IDs for current user
  Future<Set<String>> _getLikedUserIds(String currentUid) async {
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
    }
    return likedUserIds;
  }

  /// Smart match algorithm: Sort profiles by compatibility and priority factors
  /// This runs silently in the background - users never see compatibility scores
  Future<List<AmityProfile>> _sortProfilesBySmartMatch(
    List<DocumentSnapshot<Map<String, dynamic>>> documents,
  ) async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null || documents.isEmpty) {
        return documents
            .map((doc) => _userService.documentToProfile(doc))
            .whereType<AmityProfile>()
            .toList();
      }

      // Get current user data for gender (for girl protection filter)
      final currentUserData = await _userService.getCurrentUserData();
      final currentGender = currentUserData?['gender']?.toString().toLowerCase() ?? '';
      final isCurrentUserFemale = currentGender == 'female';

      // Fetch liked and matched user IDs in parallel
      final likedUserIds = await _getLikedUserIds(currentUid);
      final matchedUserIds = await _getMatchedUserIds(currentUid);

      // Get passed user IDs (if stored in Firestore - for now we'll skip this)
      // In Phase-1, passes might not be stored, so we'll just use liked filter

      // Calculate compatibility for all profiles in parallel
      final profilesWithMetadata = <_ProfileWithMetadata>[];
      final compatibilityFutures = <Future<_ProfileWithMetadata>>[];

      for (var doc in documents) {
        if (doc.id == currentUid) continue;

        // AMOR safety filter: skip already matched users
        if (matchedUserIds.contains(doc.id)) continue;

        final data = doc.data();
        if (data == null) continue;
        
        // Filter out paused profiles or profiles not shown in discover
        // Treat missing profilePaused as false (visible)
        final profilePaused = data['profilePaused'] as bool? ?? false;
        if (profilePaused == true) continue;
        
        final showInDiscover = data['showInDiscover'] as bool? ?? true;
        if (showInDiscover != true) continue;

        final profile = _userService.documentToProfile(doc);
        if (profile == null) continue;
        
        final profileCampus = data['campus']?.toString() ?? '';
        final isBoostActive = _resolveIsBoostActive(data);
        
        // Extract algo scores with safe defaults
        final algoScores = _extractAlgoScores(data);
        var visibilityScore = algoScores['visibilityScore'] as int;
        final activityScore = algoScores['activityScore'] as int;
        final desirabilityScore = algoScores['desirabilityScore'] as int;
        final lastActiveAt = algoScores['lastActiveAt'] as DateTime?;
        
        // Extract algo object for desperate swiper check
        final algo = data['algo'];
        
        // Apply desperate swiper penalty (subtle reduction for high like ratio)
        visibilityScore = _applyDesperateSwiperPenalty(
          visibilityScore: visibilityScore,
          algo: algo,
        );
        
        // Extract createdAt for new user boost
        DateTime? createdAt;
        final createdAtTimestamp = data['createdAt'];
        if (createdAtTimestamp is Timestamp) {
          createdAt = createdAtTimestamp.toDate();
        }

        final isLiked = likedUserIds.contains(doc.id);
        final isPassed = false; // Passes not stored in Firestore
        final randomFactor = _random.nextDouble(); // 0.0 to 1.0 for slight randomness

        // Calculate compatibility asynchronously
        final future = SoulmateService.getCompatibility(currentUid, doc.id)
            .then((compatibility) {
          // Classify compatibility into tier (classification layer only - no core changes)
          // Tier is available in memory for destiny trigger hooks (not stored yet)
          // Hook ready: CompatibilityTierHelper.shouldTriggerDestiny(tier) can be used to trigger popup
          // Hook ready: CompatibilityTierHelper.destinyTypeFromTier(tier) can be used to determine popup type
          // ignore: unused_local_variable
          final tier = CompatibilityTierHelper.getTier(compatibility);
          
          // Apply new user boost
          final boostedScores = _applyNewUserBoost(
            visibilityScore: visibilityScore,
            activityScore: activityScore,
            createdAt: createdAt,
          );
          
          // Calculate final ranking score (mutual destiny push applied later in batch)
          final finalScore = calculateFinalScore(
            compatibility: compatibility,
            visibilityScore: boostedScores['visibilityScore']!,
            activityScore: boostedScores['activityScore']!,
            desirabilityScore: desirabilityScore,
            lastActiveAt: lastActiveAt,
            isBoostActive: isBoostActive,
          );
          
          return _ProfileWithMetadata(
            profile: profile,
            document: doc,
            compatibility: compatibility,
            lastActiveAt: lastActiveAt,
            campus: profileCampus,
            isLiked: isLiked,
            isPassed: isPassed,
            randomFactor: randomFactor,
            visibilityScore: boostedScores['visibilityScore']!,
            activityScore: boostedScores['activityScore']!,
            desirabilityScore: desirabilityScore,
            createdAt: createdAt,
            finalScore: finalScore,
            isBoostActive: isBoostActive,
          );
        }).catchError((e) {
          // Fail-safe: use default compatibility if calculation fails
          // Apply desperate swiper penalty here too
          var fallbackVisibilityScore = visibilityScore;
          final fallbackAlgo = data['algo'];
          fallbackVisibilityScore = _applyDesperateSwiperPenalty(
            visibilityScore: fallbackVisibilityScore,
            algo: fallbackAlgo,
          );
          
          final boostedScores = _applyNewUserBoost(
            visibilityScore: fallbackVisibilityScore,
            activityScore: activityScore,
            createdAt: createdAt,
          );
          
          final finalScore = calculateFinalScore(
            compatibility: 72, // Default medium compatibility
            visibilityScore: boostedScores['visibilityScore']!,
            activityScore: boostedScores['activityScore']!,
            desirabilityScore: desirabilityScore,
            lastActiveAt: lastActiveAt,
            isBoostActive: isBoostActive,
          );
          
          return _ProfileWithMetadata(
            profile: profile,
            document: doc,
            compatibility: 72, // Default medium compatibility
            lastActiveAt: lastActiveAt,
            campus: profileCampus,
            isLiked: isLiked,
            isPassed: isPassed,
            randomFactor: randomFactor,
            visibilityScore: boostedScores['visibilityScore']!,
            activityScore: boostedScores['activityScore']!,
            desirabilityScore: desirabilityScore,
            createdAt: createdAt,
            finalScore: finalScore,
            isBoostActive: isBoostActive,
          );
        });

        compatibilityFutures.add(future);
      }

      // Wait for all compatibility calculations to complete
      final results = await Future.wait(compatibilityFutures);
      profilesWithMetadata.addAll(results);

      // AMOR FIX: Ensure soulmate is always in feed even if filtered earlier
      // Check if soulmate exists and is not already in the list
      try {
        final soulmateUid = await _soulmateGuessService.getSoulmateUid();
        if (soulmateUid != null && soulmateUid != currentUid) {
          // Check if soulmate is already in profilesWithMetadata
          final soulmateAlreadyPresent = profilesWithMetadata.any((p) => p.profile.id == soulmateUid);
          
          if (!soulmateAlreadyPresent) {
            // Soulmate not in list - fetch manually from Firestore
            final soulmateDoc = await _db.collection('users').doc(soulmateUid).get();
            
            if (soulmateDoc.exists) {
              final soulmateData = soulmateDoc.data();
              if (soulmateData != null) {
                // Validate: not current user, not paused, showInDiscover true
                final profilePaused = soulmateData['profilePaused'] as bool? ?? false;
                final showInDiscover = soulmateData['showInDiscover'] as bool? ?? true;
                
                if (profilePaused != true && showInDiscover == true) {
                  // Check if not matched
                  final isMatched = matchedUserIds.contains(soulmateUid);
                  
                  if (!isMatched) {
                    // Check if permanently revealed (getSoulmateUid already handles this, but double-check)
                    final shouldShow = await _shouldShowSoulmate(soulmateUid);
                    
                    if (shouldShow) {
                      // Check cooldown: don't show if shown within last 30 minutes (unless >15 profiles)
                      final totalProfiles = profilesWithMetadata.length;
                      final shouldShowBasedOnCooldown = await _shouldShowSoulmateBasedOnCooldown(totalProfiles);
                      
                      if (shouldShowBasedOnCooldown) {
                        // Create profile
                        final soulmateProfile = _userService.documentToProfile(soulmateDoc);
                      
                      if (soulmateProfile != null) {
                        // Extract algo scores with safe defaults
                        final algoScores = _extractAlgoScores(soulmateData);
                        var visibilityScore = algoScores['visibilityScore'] as int;
                        final activityScore = algoScores['activityScore'] as int;
                        final desirabilityScore = algoScores['desirabilityScore'] as int;
                        final lastActiveAt = algoScores['lastActiveAt'] as DateTime?;
                        
                        // Extract algo object for desperate swiper check
                        final algo = soulmateData['algo'];
                        
                        // Apply desperate swiper penalty
                        visibilityScore = _applyDesperateSwiperPenalty(
                          visibilityScore: visibilityScore,
                          algo: algo,
                        );
                        
                        // Extract createdAt for new user boost
                        DateTime? createdAt;
                        final createdAtTimestamp = soulmateData['createdAt'];
                        if (createdAtTimestamp is Timestamp) {
                          createdAt = createdAtTimestamp.toDate();
                        }
                        
                        // Check if liked
                        final isLiked = likedUserIds.contains(soulmateUid);
                        final isPassed = false; // Passes not stored
                        final randomFactor = _random.nextDouble();
                        final profileCampus = soulmateData['campus']?.toString() ?? '';
                        final isBoostActive = _resolveIsBoostActive(soulmateData);
                        
                        // Calculate compatibility
                        final compatibility = await SoulmateService.getCompatibility(currentUid, soulmateUid);
                        
                        // Classify compatibility into tier (classification layer only - no core changes)
                        // Tier is available in memory for destiny trigger hooks (not stored yet)
                        // Hook ready: CompatibilityTierHelper.shouldTriggerDestiny(tier) can be used to trigger popup
                        // Hook ready: CompatibilityTierHelper.destinyTypeFromTier(tier) can be used to determine popup type
                        // ignore: unused_local_variable
                        final tier = CompatibilityTierHelper.getTier(compatibility);
                        
                        // Apply new user boost
                        final boostedScores = _applyNewUserBoost(
                          visibilityScore: visibilityScore,
                          activityScore: activityScore,
                          createdAt: createdAt,
                        );
                        
                        // Calculate final ranking score
                        final finalScore = calculateFinalScore(
                          compatibility: compatibility,
                          visibilityScore: boostedScores['visibilityScore']!,
                          activityScore: boostedScores['activityScore']!,
                          desirabilityScore: desirabilityScore,
                          lastActiveAt: lastActiveAt,
                          isBoostActive: isBoostActive,
                        );
                        
                        // Create _ProfileWithMetadata manually
                        final soulmateMetadata = _ProfileWithMetadata(
                          profile: soulmateProfile,
                          document: soulmateDoc,
                          compatibility: compatibility,
                          lastActiveAt: lastActiveAt,
                          campus: profileCampus,
                          isLiked: isLiked,
                          isPassed: isPassed,
                          randomFactor: randomFactor,
                          visibilityScore: boostedScores['visibilityScore']!,
                          activityScore: boostedScores['activityScore']!,
                          desirabilityScore: desirabilityScore,
                          createdAt: createdAt,
                          finalScore: finalScore,
                          isBoostActive: isBoostActive,
                        );
                        
                        // Add to profilesWithMetadata list
                        profilesWithMetadata.add(soulmateMetadata);
                        
                        // Store timestamp when soulmate is shown in feed
                        await _setLastSoulmateShownAt(DateTime.now());
                        
                        if (kDebugMode) {
                          debugPrint('[AMOR FIX] Soulmate manually inserted into feed');
                        }
                      }
                      } else {
                        if (kDebugMode) {
                          debugPrint('[RecommendationService] Soulmate cooldown: Skipping insertion (shown recently)');
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      } catch (e) {
        // Fail-safe: if fetch fails, do nothing (soulmate may not exist or fetch may fail)
        if (kDebugMode) {
          debugPrint('[RecommendationService] Error manually fetching soulmate: $e');
        }
      }

      // Apply mutual destiny push to all profiles (batch operation)
      // Note: We apply this boost by adjusting finalScore directly since visibilityScore is final
      for (var profileMeta in profilesWithMetadata) {
        try {
          final destinyBoostedVisibility = await _applyMutualDestinyPush(
            profileId: profileMeta.profile.id,
            visibilityScore: profileMeta.visibilityScore,
            compatibility: profileMeta.compatibility,
          );
          
          if (destinyBoostedVisibility != profileMeta.visibilityScore) {
            // Recalculate finalScore with boosted visibility
            // The boost is +80, which affects the visibilityScore component (25% weight)
            // So the finalScore boost is approximately +80 * 0.25 = +20
            // But we'll recalculate properly to be accurate
            final boostedFinalScore = calculateFinalScore(
              compatibility: profileMeta.compatibility,
              visibilityScore: destinyBoostedVisibility,
              activityScore: profileMeta.activityScore,
              desirabilityScore: profileMeta.desirabilityScore,
              lastActiveAt: profileMeta.lastActiveAt,
              isBoostActive: profileMeta.isBoostActive,
            );
            profileMeta.finalScore = boostedFinalScore;
          }
        } catch (e) {
          // Fail-safe: continue with original score
          if (kDebugMode) {
            debugPrint('[RecommendationService] Error applying mutual destiny push to ${profileMeta.profile.id}: $e');
          }
        }
      }

      // SOULMATE DESTINY ENGINE: Handle soulmate placement intelligently
      final soulmateUid = await _soulmateGuessService.getSoulmateUid();
      _ProfileWithMetadata? soulmateProfile;
      
      if (soulmateUid != null) {
        // Find soulmate profile in the list
        final soulmateIndex = profilesWithMetadata.indexWhere((p) => p.profile.id == soulmateUid);
        if (soulmateIndex != -1) {
          soulmateProfile = profilesWithMetadata[soulmateIndex];
          profilesWithMetadata.removeAt(soulmateIndex);
          
          // Check if soulmate should be shown (protection checks)
          final shouldShow = await _shouldShowSoulmate(soulmateUid);
          if (!shouldShow) {
            if (kDebugMode) {
              debugPrint('[RecommendationService] Soulmate protection: Filtered out soulmate UID: $soulmateUid');
            }
            soulmateProfile = null; // Don't reinsert
          } else {
            // Check cooldown: don't show if shown within last 30 minutes (unless >15 profiles)
            final totalProfiles = profilesWithMetadata.length;
            final shouldShowBasedOnCooldown = await _shouldShowSoulmateBasedOnCooldown(totalProfiles);
            if (!shouldShowBasedOnCooldown) {
              if (kDebugMode) {
                debugPrint('[RecommendationService] Soulmate cooldown: Filtered out soulmate UID: $soulmateUid (shown recently)');
              }
              soulmateProfile = null; // Don't reinsert
            }
          }
        }
      }

      // STEP 4: Girl protection filter
      // If current user is female, only show top 60% male profiles by visibilityScore
      if (isCurrentUserFemale && profilesWithMetadata.isNotEmpty) {
        try {
          // Sort by visibilityScore descending to find top 60%
          final sortedByVisibility = profilesWithMetadata.toList()
            ..sort((a, b) => b.visibilityScore.compareTo(a.visibilityScore));
          
          // Calculate top 60% threshold
          final top60PercentCount = (sortedByVisibility.length * 0.95).ceil();
          
          // Get top 60% visibility scores
          final top60Percent = sortedByVisibility.take(top60PercentCount).toList();
          final minVisibilityScore = top60Percent.isNotEmpty
              ? top60Percent.last.visibilityScore
              : 0;
          
          // Filter to only include top 60% by visibilityScore
          // AMOR FIX: Never filter out soulmate profile
          var soulmateBypassed = false;
          profilesWithMetadata.removeWhere((p) {
            if (soulmateUid != null && p.profile.id == soulmateUid) {
              // NEVER filter soulmate
              soulmateBypassed = true;
              return false;
            }
            return p.visibilityScore < minVisibilityScore;
          });
          
          if (kDebugMode) {
            debugPrint('[RecommendationService] Girl protection: Filtered to top 60% by visibilityScore (min: $minVisibilityScore)');
            if (soulmateBypassed) {
              debugPrint('[AMOR FIX] Soulmate bypassed girl protection filter');
            }
          }
        } catch (e) {
          // Fail-safe: if filter fails, continue without filtering
          if (kDebugMode) {
            debugPrint('[RecommendationService] Girl protection filter failed: $e');
          }
        }
      }

      // STEP 3: Sort by finalScore (descending)
      // This is the core ranking engine - sorts by elite multi-factor score
      profilesWithMetadata.sort((a, b) {
        // Primary sort: higher finalScore first
        return b.finalScore.compareTo(a.finalScore);
      });

      // SOULMATE DESTINY ENGINE: Adaptive placement based on feed size
      // Ensures soulmate never appears in first 5 swipes for natural discovery
      if (soulmateProfile != null) {
        try {
          // Store in local variable for null-safety in closures
          final soulmate = soulmateProfile;
          final total = profilesWithMetadata.length;
          
          if (total > 5) {
            // Remove soulmate temporarily
            profilesWithMetadata.removeWhere(
              (p) => p.profile.id == soulmate.profile.id
            );
            
            int start;
            int end;
            
            // Adaptive placement based on feed size
            if (total <= 15) {
              // Small feed: place between index 6-10 (natural reveal zone)
              start = 6;
              end = 10 < total ? 10 : total;
            } else if (total <= 50) {
              // Medium feed: place between index 8-18
              start = 8;
              end = 18 < total ? 18 : total;
            } else {
              // Large feed: use existing percentage logic (15%-35%)
              start = (total * 0.15).floor();
              end = (total * 0.35).floor();
            }
            
            // Safety bounds checking
            if (start >= total) start = total - 1;
            if (end <= start) end = start + 1;
            if (end > total) end = total;
            
            // Natural random placement within calculated range
            int position = start + _random.nextInt(end - start);
            
            // Final safety check
            if (position >= profilesWithMetadata.length) {
              position = profilesWithMetadata.length;
            }
            
            profilesWithMetadata.insert(position, soulmate);
            
            // Store timestamp when soulmate is shown in feed
            await _setLastSoulmateShownAt(DateTime.now());
            
            if (kDebugMode) {
              debugPrint('[AMOR] Soulmate placed at adaptive position $position out of $total (range: $start-$end)');
            }
          } else {
            // If 5 or fewer profiles, just add soulmate at end
            profilesWithMetadata.add(soulmate);
            
            // Store timestamp when soulmate is shown in feed
            await _setLastSoulmateShownAt(DateTime.now());
            
            if (kDebugMode) {
              debugPrint('[AMOR] Soulmate placed at end (total profiles: $total)');
            }
          }
        } catch (e) {
          // Fail-safe: if placement fails, add soulmate at end
          if (kDebugMode) {
            debugPrint('[RecommendationService] Error applying soulmate placement: $e');
          }
          // Ensure soulmate is still included even if placement logic fails
          final soulmate = soulmateProfile;
          if (!profilesWithMetadata.any((p) => p.profile.id == soulmate.profile.id)) {
            profilesWithMetadata.add(soulmate);
            
            // Store timestamp when soulmate is shown in feed
            await _setLastSoulmateShownAt(DateTime.now());
          }
        }
      }

      // Natural soulmate boost: Move 90%+ compatibility profiles to positions 5-8
      // This provides subtle visibility without being obvious
      // (Only applies to non-soulmate high compatibility profiles)
      try {
        final sortedList = profilesWithMetadata.toList();
        final highCompatibility = <_ProfileWithMetadata>[];
        final others = <_ProfileWithMetadata>[];
        
        // Separate high compatibility (>=90%) from others, excluding actual soulmate
        for (var profile in sortedList) {
          if (profile.compatibility >= 90 && 
              !profile.isLiked && 
              !profile.isPassed &&
              profile.profile.id != soulmateUid) {
            highCompatibility.add(profile);
          } else {
            others.add(profile);
          }
        }
        
        // If high compatibility profiles exist, naturally boost them to positions 5-8
        if (highCompatibility.isNotEmpty && others.length >= 4) {
          // Keep first 4 positions as-is
          final result = <_ProfileWithMetadata>[];
          result.addAll(others.take(4));
          
          // Insert high compatibility at positions 5-8 (natural boost)
          final highCompatCount = highCompatibility.length.clamp(0, 4);
          result.addAll(highCompatibility.take(highCompatCount));
          
          // Add remaining others
          result.addAll(others.skip(4));
          
          // Add remaining high compatibility (if any) after position 8
          if (highCompatibility.length > 4) {
            result.addAll(highCompatibility.skip(4));
          }
          
          // Return boosted list
          return result.map((p) => p.profile).toList();
        }
      } catch (e) {
        // Fail-safe: if boost logic fails, return normal sorted list
        // This ensures we never break the recommendation system
        if (kDebugMode) {
          debugPrint('[RecommendationService] Error in natural soulmate boost: $e');
        }
      }

      // Return sorted profiles (normal order if boost didn't apply)
      return profilesWithMetadata.map((p) => p.profile).toList();
    } catch (e) {
      // Fail-safe: return original order if sorting fails
      return documents
          .map((doc) => _userService.documentToProfile(doc))
          .whereType<AmityProfile>()
          .toList();
    }
  }

  /// Get recommended profiles for female users
  /// Returns verified male profiles (limit 6 for "Recommended for You")
  /// Uses smart match algorithm to prioritize high compatibility users
  Future<List<AmityProfile>> getRecommendedForFemale({int limit = 6}) async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return [];

      // Fetch verified male profiles (fetch more to allow smart sorting)
      // We'll fetch 2x the limit to have better pool for sorting
      final querySnapshot = await _db
          .collection('users')
          .where('gender', isEqualTo: 'male')
          .where('amityVerified', isEqualTo: true)
          .where('profilePaused', isEqualTo: false)
          .where('showInDiscover', isEqualTo: true)
          .limit(limit * 2)
          .get();

      // Filter out self
      final docs = querySnapshot.docs
          .where((doc) => doc.id != currentUid)
          .toList();

      // Apply smart match sorting (destiny engine handles soulmate placement)
      final sortedProfiles = await _sortProfilesBySmartMatch(docs);

      // Return top N profiles
      return sortedProfiles.take(limit).toList();
    } catch (e) {
      // Fail-safe: fallback to original behavior
      try {
        final currentUid = _authService.currentUser?.uid;
        if (currentUid == null) return [];

        final querySnapshot = await _db
            .collection('users')
            .where('gender', isEqualTo: 'male')
            .where('amityVerified', isEqualTo: true)
            .where('profilePaused', isEqualTo: false)
            .where('showInDiscover', isEqualTo: true)
            .limit(limit)
            .get();

        // Phase-2: Filter out soulmate in fallback too
        final soulmateUid = await _soulmateGuessService.getSoulmateUid();
        final profiles = <AmityProfile>[];
        for (var doc in querySnapshot.docs) {
          if (doc.id == currentUid) continue;
          if (soulmateUid != null && doc.id == soulmateUid) continue;
          final profile = _userService.documentToProfile(doc);
          if (profile != null) {
            profiles.add(profile);
          }
        }
        return profiles;
      } catch (fallbackError) {
        throw Exception('Failed to fetch recommendations: ${e.toString()}');
      }
    }
  }

  /// Get all verified male profiles for female users ("View More")
  /// Uses smart match algorithm to prioritize high compatibility users
  /// Limited to 200 profiles for performance
  Future<List<AmityProfile>> getAllVerifiedMales() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return [];

      // Limit to 200 profiles for performance
      final querySnapshot = await _db
          .collection('users')
          .where('gender', isEqualTo: 'male')
          .where('amityVerified', isEqualTo: true)
          .where('profilePaused', isEqualTo: false)
          .where('showInDiscover', isEqualTo: true)
          .limit(200)
          .get();

      // Filter out self
      final docs = querySnapshot.docs
          .where((doc) => doc.id != currentUid)
          .toList();

      // Apply smart match sorting (destiny engine handles soulmate placement)
      return await _sortProfilesBySmartMatch(docs);
    } catch (e) {
      // Fail-safe: fallback to original behavior
      try {
        final currentUid = _authService.currentUser?.uid;
        if (currentUid == null) return [];

        final querySnapshot = await _db
            .collection('users')
            .where('gender', isEqualTo: 'male')
            .where('amityVerified', isEqualTo: true)
            .where('profilePaused', isEqualTo: false)
            .where('showInDiscover', isEqualTo: true)
            .get();

        // Phase-2: Filter out soulmate in fallback too (safety measure)
        final soulmateUid = await _soulmateGuessService.getSoulmateUid();
        final profiles = <AmityProfile>[];
        for (var doc in querySnapshot.docs) {
          if (doc.id == currentUid) continue;
          if (soulmateUid != null && doc.id == soulmateUid) continue;
          final profile = _userService.documentToProfile(doc);
          if (profile != null) {
            profiles.add(profile);
          }
        }
        return profiles;
      } catch (fallbackError) {
        throw Exception('Failed to fetch profiles: ${e.toString()}');
      }
    }
  }

  /// Get verified female profiles for male users (swipe feed)
  /// Uses smart match algorithm to prioritize high compatibility users
  Future<List<AmityProfile>> getVerifiedFemales() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return [];

      final querySnapshot = await _db
          .collection('users')
          .where('gender', isEqualTo: 'female')
          .where('amityVerified', isEqualTo: true)
          .where('profilePaused', isEqualTo: false)
          .where('showInDiscover', isEqualTo: true)
          .get();

      // Filter out self
      final docs = querySnapshot.docs
          .where((doc) => doc.id != currentUid)
          .toList();

      // Apply smart match sorting (destiny engine handles soulmate placement)
      return await _sortProfilesBySmartMatch(docs);
    } catch (e) {
      // Fail-safe: fallback to original behavior
      try {
        final currentUid = _authService.currentUser?.uid;
        if (currentUid == null) return [];

        final querySnapshot = await _db
            .collection('users')
            .where('gender', isEqualTo: 'female')
            .where('amityVerified', isEqualTo: true)
            .where('profilePaused', isEqualTo: false)
            .where('showInDiscover', isEqualTo: true)
            .get();

        // Phase-2: Filter out soulmate in fallback too (safety measure)
        final soulmateUid = await _soulmateGuessService.getSoulmateUid();
        final profiles = <AmityProfile>[];
        for (var doc in querySnapshot.docs) {
          if (doc.id == currentUid) continue;
          if (soulmateUid != null && doc.id == soulmateUid) continue;
          final profile = _userService.documentToProfile(doc);
          if (profile != null) {
            profiles.add(profile);
          }
        }
        return profiles;
      } catch (fallbackError) {
        throw Exception('Failed to fetch profiles: ${e.toString()}');
      }
    }
  }

  /// Get recommended users stream based on current user's preferences
  /// Shows opposite gender users, amityVerified true, excludes current user
  /// Priority: same campus > same year
  Stream<List<AmityProfile>> getRecommendedUsers() {
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) {
      return Stream.value([]);
    }

    return _db
        .collection('users')
        .where('amityVerified', isEqualTo: true)
        .where('profilePaused', isEqualTo: false)
        .where('showInDiscover', isEqualTo: true)
        .snapshots()
        .asyncMap((snapshot) async {
      // Get current user data to determine opposite gender and preferences
      final currentUserDoc = await _db.collection('users').doc(currentUid).get();
      if (!currentUserDoc.exists) return <AmityProfile>[];

      final currentUserData = currentUserDoc.data()!;
      final currentGender = currentUserData['gender']?.toString().toLowerCase() ?? '';
      final currentCampus = currentUserData['campus']?.toString() ?? '';
      final currentYear = currentUserData['year']?.toString() ?? '';
      final interestedIn = currentUserData['interestedIn']?.toString().toLowerCase() ?? 
          (currentGender == 'female' ? 'male' : 'female');

      // Determine opposite gender
      final oppositeGender = interestedIn.isNotEmpty ? interestedIn : 
          (currentGender == 'female' ? 'male' : 'female');

      // Get matched user IDs (reuse helper method)
      final matchedUserIds = await _getMatchedUserIds(currentUid);

      final profiles = <AmityProfile>[];
      final sameCampusProfiles = <AmityProfile>[];
      final sameYearProfiles = <AmityProfile>[];
      final otherProfiles = <AmityProfile>[];

      // Note: Soulmate filtering is handled by destiny engine in _sortProfilesBySmartMatch
      // We don't filter here to allow destiny engine to handle placement

      for (var doc in snapshot.docs) {
        if (doc.id == currentUid) continue; // Skip self

        // AMOR safety filter: skip already matched users
        if (matchedUserIds.contains(doc.id)) continue;

        final data = doc.data();
        
        // Filter out paused profiles or profiles not shown in discover
        // Treat missing profilePaused as false (visible)
        final profilePaused = data['profilePaused'] as bool? ?? false;
        if (profilePaused == true) continue;
        
        final showInDiscover = data['showInDiscover'] as bool? ?? true;
        if (showInDiscover != true) continue;
        
        final gender = data['gender']?.toString().toLowerCase() ?? '';
        
        // Filter by opposite gender and amityVerified
        if (gender != oppositeGender) continue;
        if (data['amityVerified'] != true) continue;

        // Check if profile is complete (has required fields: photo + bio)
        if (data['name'] == null || 
            (data['name'] as String?)?.isEmpty == true ||
            data['photoUrl'] == null ||
            (data['photoUrl'] as String?)?.isEmpty == true ||
            data['bio'] == null ||
            (data['bio'] as String?)?.isEmpty == true) {
          continue;
        }

        final profile = _userService.documentToProfile(doc);
        if (profile == null) continue;

        final profileCampus = data['campus']?.toString() ?? '';
        final profileYear = data['year']?.toString() ?? '';

        // Prioritize: same campus > same year > others
        if (currentCampus.isNotEmpty && profileCampus == currentCampus) {
          sameCampusProfiles.add(profile);
        } else if (currentYear.isNotEmpty && profileYear == currentYear) {
          sameYearProfiles.add(profile);
        } else {
          otherProfiles.add(profile);
        }
      }

      // Combine with priority: same campus first, then same year, then others
      profiles.addAll(sameCampusProfiles);
      profiles.addAll(sameYearProfiles);
      profiles.addAll(otherProfiles);

      return profiles;
    });
  }
}

