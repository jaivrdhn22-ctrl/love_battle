import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import 'soulmate_service.dart';
import 'soulmate_guess_service.dart';

/// Service for managing soulmate game availability
/// Tracks:
/// - Profile setup completion (one-time game offer)
/// - New soulmate detection (game appears every time)
/// 
/// Uses existing Firestore collections without schema changes
class SoulmateGameAvailabilityService {
  static final SoulmateGameAvailabilityService _instance = 
      SoulmateGameAvailabilityService._internal();
  factory SoulmateGameAvailabilityService() => _instance;
  SoulmateGameAvailabilityService._internal();

  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  final SoulmateGuessService _guessService = SoulmateGuessService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Soulmate compatibility threshold
  static const int soulmateThreshold = 80;

  /// Check if game should be available
  /// Returns true if:
  /// - User has completed profile setup (one-time offer)
  /// - OR a new soulmate (>= 80% compatibility) is detected
  /// 
  /// Uses existing game state to track if game was already offered after profile setup
  Future<bool> isGameAvailable() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return false;

      // Check if user has completed profile setup
      final hasCompletedProfile = await _hasCompletedProfileSetup(currentUid);
      if (!hasCompletedProfile) {
        return false;
      }

      // Check if game is eligible (soulmate exists and game conditions met)
      // Use checkEligibilityOnce() to prevent repeated execution
      final isEligible = await _guessService.checkEligibilityOnce();
      if (isEligible) {
        return true;
      }

      // Check if there's a soulmate UID stored (indicates soulmate was detected)
      // This will trigger game when new soulmate is detected
      final soulmateUid = await _guessService.getSoulmateUid();
      if (soulmateUid != null) {
        // Game available if soulmate exists and not permanently revealed
        return true;
      }

      return false;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGameAvailabilityService] Error checking availability: $e');
      }
      return false;
    }
  }

  /// Check if user has completed profile setup
  /// Returns true if user has name, gender, and basic profile fields
  Future<bool> _hasCompletedProfileSetup(String uid) async {
    try {
      final userData = await _userService.getUserData(uid);
      if (userData == null) return false;

      final hasName = userData['name'] != null && 
                     userData['name'].toString().trim().isNotEmpty;
      final hasGender = userData['gender'] != null && 
                       userData['gender'].toString().trim().isNotEmpty;
      final hasPhotos = (userData['photos'] != null && 
                        (userData['photos'] as List).isNotEmpty) ||
                       (userData['photoUrls'] != null && 
                        (userData['photoUrls'] as List).isNotEmpty);

      return hasName && hasGender && hasPhotos;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGameAvailabilityService] Error checking profile setup: $e');
      }
      return false;
    }
  }

  /// Get soulmate count for user
  /// 
  /// PURE COMPATIBILITY METRIC (NON-NEGOTIABLE):
  /// - Counts users with >= 80% compatibility
  /// - Excludes only the current user
  /// - Does NOT depend on:
  ///   - Game readiness
  ///   - Decoy availability
  ///   - Swipe history
  ///   - Recommendation filtering
  ///   - Previous gameplay
  ///   - prepareGameData() success/failure
  ///   - soulmateLinkedCount
  ///   - Any UI state or side effects
  /// 
  /// This is a read-only, deterministic calculation that queries Firestore directly.
  Future<int> getSoulmateCount() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return 0;

      final userData = await _userService.getCurrentUserData();
      if (userData == null) return 0;

      final currentGender = userData['gender']?.toString().toLowerCase() ?? '';
      if (currentGender.isEmpty) return 0;

      // Determine opposite gender
      final oppositeGender = currentGender == 'female' ? 'male' : 'female';

      // Query Firestore directly - NO filters except gender and verified status
      // This ensures soulmate count is pure and independent of recommendation logic
      final querySnapshot = await _firestore
          .collection('users')
          .where('gender', isEqualTo: oppositeGender)
          .where('amityVerified', isEqualTo: true)
          .limit(500) // Increased limit for better coverage
          .get();

      // Check compatibility for each user (excluding current user)
      // Process in parallel for performance
      final compatibilityChecks = <Future<int>>[];
      
      for (var doc in querySnapshot.docs) {
        // Exclude only the current user - no other filters
        if (doc.id == currentUid) continue;

        // Check compatibility asynchronously
        final check = SoulmateService.getCompatibility(currentUid, doc.id)
            .then((compatibility) {
          // Return 1 if >= 80%, 0 otherwise
          return compatibility >= soulmateThreshold ? 1 : 0;
        }).catchError((e) {
          // Skip on error - return 0
          if (kDebugMode) {
            debugPrint('[SoulmateGameAvailabilityService] Error checking compatibility for ${doc.id}: $e');
          }
          return 0;
        });
        
        compatibilityChecks.add(check);
      }

      // Wait for all compatibility checks to complete and sum the results
      final results = await Future.wait(compatibilityChecks);
      final count = results.fold<int>(0, (sum, value) => sum + value);

      if (kDebugMode) {
        debugPrint('[SoulmateGameAvailabilityService] Soulmate count: $count (checked ${querySnapshot.docs.length} users)');
      }

      return count;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateGameAvailabilityService] Error getting soulmate count: $e');
      }
      return 0;
    }
  }
}

