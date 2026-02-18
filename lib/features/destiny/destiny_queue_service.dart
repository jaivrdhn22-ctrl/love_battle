import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/enums/compatibility_tier.dart';
import '../../core/utils/compatibility_tier_helper.dart';
import '../../features/profile/models/profile_model.dart';
import '../../shared/services/auth_service.dart';
import '../../shared/services/user_service.dart';
import '../../shared/services/recommendation_service.dart';
import '../soulmate/services/soulmate_service.dart';

/// Destiny Queue Service
/// 
/// Manages Firebase-based destiny queue system where users can play
/// destiny game only once every 24 hours, with queued profiles from
/// 3 compatibility tiers stored in Firebase.
/// 
/// Firestore Structure:
/// users/{userId}/destinyData:
///   - lastPlayedAt: timestamp
///   - playedProfileIds: array<string>
///   - missedProfileId: string (optional)
///   - missedTier: string (optional)
class DestinyQueueService {
  DestinyQueueService._();
  static final DestinyQueueService _instance = DestinyQueueService._();
  factory DestinyQueueService() => _instance;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  final RecommendationService _recommendationService = RecommendationService();

  /// Get current user's destiny data document reference
  DocumentReference<Map<String, dynamic>>? get _destinyDataDoc {
    final uid = _authService.currentUser?.uid;
    if (uid == null) return null;
    return _firestore.collection('users').doc(uid);
  }

  /// Get destiny data from Firestore
  /// Returns null if user not authenticated or data doesn't exist
  Future<Map<String, dynamic>?> _getDestinyData() async {
    final doc = _destinyDataDoc;
    if (doc == null) return null;

    try {
      final snapshot = await doc.get();
      final data = snapshot.data();
      return data?['destinyData'] as Map<String, dynamic>?;
    } catch (e) {
      // Fail-safe: return null on error
      return null;
    }
  }

  /// Update destiny data in Firestore
  /// Uses merge: true to preserve other user fields
  Future<void> _updateDestinyData(Map<String, dynamic> updates) async {
    final doc = _destinyDataDoc;
    if (doc == null) return;

    try {
      await doc.set({
        'destinyData': updates,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      // Fail-safe: silently ignore errors
    }
  }

  /// Check if user can play destiny game today
  /// 
  /// Returns true if:
  /// - Never played before, OR
  /// - Last played was 24+ hours ago
  /// 
  /// Returns false if:
  /// - Played within last 24 hours
  Future<bool> canPlayToday() async {
    try {
      final destinyData = await _getDestinyData();
      if (destinyData == null) {
        // No destiny data - user can play
        return true;
      }

      final lastPlayedAt = destinyData['lastPlayedAt'];
      if (lastPlayedAt == null) {
        // Never played - can play
        return true;
      }

      // Check if lastPlayedAt is a Timestamp
      DateTime? lastPlayed;
      if (lastPlayedAt is Timestamp) {
        lastPlayed = lastPlayedAt.toDate();
      } else if (lastPlayedAt is DateTime) {
        lastPlayed = lastPlayedAt;
      } else {
        // Invalid format - allow play
        return true;
      }

      // Check if 24 hours have passed
      final now = DateTime.now();
      final diff = now.difference(lastPlayed);
      return diff.inHours >= 24;
    } catch (e) {
      // Fail-safe: allow play on error
      return true;
    }
  }

  /// Get next eligible profile for destiny game
  /// 
  /// Priority order:
  /// 1. soulmate (90%+)
  /// 2. madeForYou (80-89%)
  /// 3. strongSpark (70-79%)
  /// 
  /// Skips profiles already in playedProfileIds.
  /// 
  /// Returns:
  /// - Map with 'profile' (AmityProfile) and 'tier' (CompatibilityTier)
  /// - null if no eligible profile found
  Future<Map<String, dynamic>?> getNextEligibleProfile() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return null;

      // Get played profile IDs
      final destinyData = await _getDestinyData();
      final playedProfileIds = (destinyData?['playedProfileIds'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toSet() ?? <String>{};

      // Get current user data to determine gender
      final userData = await _userService.getCurrentUserData();
      if (userData == null) return null;

      final currentGender = userData['gender']?.toString().toLowerCase() ?? '';
      if (currentGender.isEmpty) return null;

      // Fetch profiles based on gender
      List<AmityProfile> profiles;
      if (currentGender == 'female') {
        // For females: get recommended + all verified males
        final recommended = await _recommendationService.getRecommendedForFemale(limit: 6);
        final allProfiles = await _recommendationService.getAllVerifiedMales();
        final recommendedIds = recommended.map((p) => p.id).toSet();
        final others = allProfiles.where((p) => !recommendedIds.contains(p.id)).toList();
        profiles = [...recommended, ...others];
      } else {
        // For males: get verified females
        profiles = await _recommendationService.getVerifiedFemales();
      }

      // Filter out already played profiles
      profiles = profiles.where((p) => !playedProfileIds.contains(p.id)).toList();

      if (profiles.isEmpty) return null;

      // Check compatibility for each profile and group by tier
      final soulmateProfiles = <AmityProfile>[];
      final madeForYouProfiles = <AmityProfile>[];
      final strongSparkProfiles = <AmityProfile>[];

      // Limit to first 50 profiles to avoid too many API calls
      final profilesToCheck = profiles.take(50).toList();

      for (final profile in profilesToCheck) {
        try {
          final compatibility = await SoulmateService.getCompatibility(
            currentUid,
            profile.id,
          );
          final tier = CompatibilityTierHelper.getTier(compatibility);

          if (tier == CompatibilityTier.soulmate) {
            soulmateProfiles.add(profile);
          } else if (tier == CompatibilityTier.madeForYou) {
            madeForYouProfiles.add(profile);
          } else if (tier == CompatibilityTier.strongSpark) {
            strongSparkProfiles.add(profile);
          }
        } catch (_) {
          // Skip profile on error
          continue;
        }
      }

      // Return highest tier profile available
      if (soulmateProfiles.isNotEmpty) {
        return {
          'profile': soulmateProfiles.first,
          'tier': CompatibilityTier.soulmate,
        };
      } else if (madeForYouProfiles.isNotEmpty) {
        return {
          'profile': madeForYouProfiles.first,
          'tier': CompatibilityTier.madeForYou,
        };
      } else if (strongSparkProfiles.isNotEmpty) {
        return {
          'profile': strongSparkProfiles.first,
          'tier': CompatibilityTier.strongSpark,
        };
      }

      return null;
    } catch (e) {
      // Fail-safe: return null on error
      return null;
    }
  }

  /// Mark profile as played
  /// 
  /// When user plays destiny game:
  /// - Adds profileId to playedProfileIds
  /// - Updates lastPlayedAt = now
  /// - Clears missedProfileId and missedTier
  /// 
  /// Parameters:
  /// - [profileId]: ID of profile that was played
  Future<void> markPlayed(String profileId) async {
    try {
      final destinyData = await _getDestinyData() ?? {};
      final playedProfileIds = (destinyData['playedProfileIds'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toList() ?? <String>[];

      // Add profileId if not already in list
      if (!playedProfileIds.contains(profileId)) {
        playedProfileIds.add(profileId);
      }

      // Update destiny data
      await _updateDestinyData({
        'lastPlayedAt': FieldValue.serverTimestamp(),
        'playedProfileIds': playedProfileIds,
        'missedProfileId': FieldValue.delete(),
        'missedTier': FieldValue.delete(),
      });
    } catch (e) {
      // Fail-safe: silently ignore errors
    }
  }

  /// Mark profile as missed
  /// 
  /// If popup is shown but user closes it:
  /// - Stores missedProfileId and missedTier
  /// - Does NOT add to playedProfileIds
  /// 
  /// Parameters:
  /// - [profileId]: ID of profile that was missed
  /// - [tier]: CompatibilityTier of the missed profile
  Future<void> markMissed(String profileId, CompatibilityTier tier) async {
    try {
      final tierString = _tierToString(tier);
      await _updateDestinyData({
        'missedProfileId': profileId,
        'missedTier': tierString,
      });
    } catch (e) {
      // Fail-safe: silently ignore errors
    }
  }

  /// Get missed destiny information
  /// 
  /// Returns:
  /// - Map with 'profileId' and 'tier' if missed destiny exists
  /// - null if no missed destiny
  /// 
  /// This will be used later in Settings screen for "Missed destiny" feature
  Future<Map<String, dynamic>?> getMissedDestiny() async {
    try {
      final destinyData = await _getDestinyData();
      if (destinyData == null) return null;

      final missedProfileId = destinyData['missedProfileId']?.toString();
      final missedTier = destinyData['missedTier']?.toString();

      if (missedProfileId == null || missedTier == null) {
        return null;
      }

      return {
        'profileId': missedProfileId,
        'tier': _stringToTier(missedTier),
      };
    } catch (e) {
      // Fail-safe: return null on error
      return null;
    }
  }

  /// Convert CompatibilityTier to string for Firestore storage
  String _tierToString(CompatibilityTier tier) {
    switch (tier) {
      case CompatibilityTier.soulmate:
        return 'soulmate';
      case CompatibilityTier.madeForYou:
        return 'madeForYou';
      case CompatibilityTier.strongSpark:
        return 'strongSpark';
      default:
        return 'normal';
    }
  }

  /// Convert string to CompatibilityTier from Firestore
  CompatibilityTier _stringToTier(String tierString) {
    switch (tierString) {
      case 'soulmate':
        return CompatibilityTier.soulmate;
      case 'madeForYou':
        return CompatibilityTier.madeForYou;
      case 'strongSpark':
        return CompatibilityTier.strongSpark;
      default:
        return CompatibilityTier.normal;
    }
  }
}

