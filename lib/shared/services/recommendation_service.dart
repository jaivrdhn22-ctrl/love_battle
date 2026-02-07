import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../features/profile/models/profile_model.dart';
import '../../features/soulmate/services/soulmate_service.dart';
import '../../features/soulmate/services/soulmate_guess_service.dart';
import 'auth_service.dart';
import 'user_service.dart';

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

  _ProfileWithMetadata({
    required this.profile,
    required this.document,
    required this.compatibility,
    this.lastActiveAt,
    required this.campus,
    required this.isLiked,
    required this.isPassed,
    required this.randomFactor,
  });
}

/// Service for fetching recommended profiles based on Phase-1 logic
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
  final Random _random = Random();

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

      // Get current user data for campus comparison
      final currentUserData = await _userService.getCurrentUserData();
      final currentCampus = currentUserData?['campus']?.toString() ?? '';

      // Phase-2: Get liked user IDs (fetch once for efficiency, with limit for performance)
      final likedUserIds = <String>{};
      try {
        final likedSnapshot = await _db
            .collection('likes')
            .where('fromUid', isEqualTo: currentUid)
            .limit(500) // Phase-2: Limit to prevent excessive reads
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

      // Get passed user IDs (if stored in Firestore - for now we'll skip this)
      // In Phase-1, passes might not be stored, so we'll just use liked filter

      // Calculate compatibility for all profiles in parallel
      final profilesWithMetadata = <_ProfileWithMetadata>[];
      final compatibilityFutures = <Future<_ProfileWithMetadata>>[];

      for (var doc in documents) {
        if (doc.id == currentUid) continue;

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
        
        // Extract lastActiveAt timestamp
        DateTime? lastActiveAt;
        final lastActiveTimestamp = data['lastActiveAt'];
        if (lastActiveTimestamp is Timestamp) {
          lastActiveAt = lastActiveTimestamp.toDate();
        }

        final isLiked = likedUserIds.contains(doc.id);
        final isPassed = false; // Phase-1: passes not stored in Firestore
        final randomFactor = _random.nextDouble(); // 0.0 to 1.0 for slight randomness

        // Calculate compatibility asynchronously
        final future = SoulmateService.getCompatibility(currentUid, doc.id)
            .then((compatibility) {
          return _ProfileWithMetadata(
            profile: profile,
            document: doc,
            compatibility: compatibility,
            lastActiveAt: lastActiveAt,
            campus: profileCampus,
            isLiked: isLiked,
            isPassed: isPassed,
            randomFactor: randomFactor,
          );
        }).catchError((e) {
          // Fail-safe: use default compatibility if calculation fails
          return _ProfileWithMetadata(
            profile: profile,
            document: doc,
            compatibility: 72, // Default medium compatibility
            lastActiveAt: lastActiveAt,
            campus: profileCampus,
            isLiked: isLiked,
            isPassed: isPassed,
            randomFactor: randomFactor,
          );
        });

        compatibilityFutures.add(future);
      }

      // Wait for all compatibility calculations to complete
      final results = await Future.wait(compatibilityFutures);
      profilesWithMetadata.addAll(results);

      // Phase-2: Filter out soulmate if exists and not permanently revealed
      final soulmateUid = await _soulmateGuessService.getSoulmateUid();
      if (soulmateUid != null) {
        profilesWithMetadata.removeWhere((p) => p.profile.id == soulmateUid);
        if (kDebugMode) {
          debugPrint('[RecommendationService] Filtered out soulmate UID: $soulmateUid');
        }
      }

      // Sort by priority factors
      final now = DateTime.now();
      profilesWithMetadata.sort((a, b) {
        // 1. Higher compatibility first (primary sort)
        if (a.compatibility != b.compatibility) {
          return b.compatibility.compareTo(a.compatibility);
        }

        // 2. Recently active users first (within 48 hours)
        final aIsRecent = a.lastActiveAt != null &&
            now.difference(a.lastActiveAt!).inHours < 48;
        final bIsRecent = b.lastActiveAt != null &&
            now.difference(b.lastActiveAt!).inHours < 48;
        
        if (aIsRecent != bIsRecent) {
          return aIsRecent ? -1 : 1;
        }

        // If both are recent, prefer more recent
        if (aIsRecent && bIsRecent && a.lastActiveAt != null && b.lastActiveAt != null) {
          return b.lastActiveAt!.compareTo(a.lastActiveAt!);
        }

        // 3. Same campus first (if current user has campus)
        if (currentCampus.isNotEmpty) {
          final aSameCampus = a.campus == currentCampus;
          final bSameCampus = b.campus == currentCampus;
          if (aSameCampus != bSameCampus) {
            return aSameCampus ? -1 : 1;
          }
        }

        // 4. Users not already liked/passed first
        if (a.isLiked != b.isLiked) {
          return a.isLiked ? 1 : -1;
        }
        if (a.isPassed != b.isPassed) {
          return a.isPassed ? 1 : -1;
        }

        // 5. Slight randomness to avoid predictability
        return a.randomFactor.compareTo(b.randomFactor);
      });

      // Natural soulmate boost: Move 90%+ compatibility profiles to positions 5-8
      // This provides subtle visibility without being obvious
      try {
        final sortedList = profilesWithMetadata.toList();
        final soulmates = <_ProfileWithMetadata>[];
        final nonSoulmates = <_ProfileWithMetadata>[];
        
        // Separate soulmates (>=90%) from others
        for (var profile in sortedList) {
          if (profile.compatibility >= 90 && !profile.isLiked && !profile.isPassed) {
            soulmates.add(profile);
          } else {
            nonSoulmates.add(profile);
          }
        }
        
        // If soulmates exist, naturally boost them to positions 5-8
        if (soulmates.isNotEmpty && nonSoulmates.length >= 4) {
          // Keep first 4 positions as-is (non-soulmates)
          final result = <_ProfileWithMetadata>[];
          result.addAll(nonSoulmates.take(4));
          
          // Insert soulmates at positions 5-8 (natural boost)
          final soulmateCount = soulmates.length.clamp(0, 4); // Max 4 soulmates in boost zone
          result.addAll(soulmates.take(soulmateCount));
          
          // Add remaining non-soulmates
          result.addAll(nonSoulmates.skip(4));
          
          // Add remaining soulmates (if any) after position 8
          if (soulmates.length > 4) {
            result.addAll(soulmates.skip(4));
          }
          
          // Return boosted list
          return result.map((p) => p.profile).toList();
        }
      } catch (e) {
        // Fail-safe: if boost logic fails, return normal sorted list
        // This ensures we never break the recommendation system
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

      // Phase-2: Filter out soulmate if exists and not permanently revealed
      final soulmateUid = await _soulmateGuessService.getSoulmateUid();
      final filteredDocs = soulmateUid != null
          ? docs.where((doc) => doc.id != soulmateUid).toList()
          : docs;

      // Apply smart match sorting
      final sortedProfiles = await _sortProfilesBySmartMatch(filteredDocs);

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
  /// Phase-2: Enhanced with pagination limit for performance (max 200 profiles)
  Future<List<AmityProfile>> getAllVerifiedMales() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return [];

      // Phase-2: Limit to 200 profiles for performance (handles 500-5000 users efficiently)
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

      // Phase-2: Filter out soulmate if exists and not permanently revealed
      final soulmateUid = await _soulmateGuessService.getSoulmateUid();
      final filteredDocs = soulmateUid != null
          ? docs.where((doc) => doc.id != soulmateUid).toList()
          : docs;

      // Apply smart match sorting
      return await _sortProfilesBySmartMatch(filteredDocs);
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

      // Phase-2: Filter out soulmate if exists and not permanently revealed
      final soulmateUid = await _soulmateGuessService.getSoulmateUid();
      final filteredDocs = soulmateUid != null
          ? docs.where((doc) => doc.id != soulmateUid).toList()
          : docs;

      // Apply smart match sorting
      return await _sortProfilesBySmartMatch(filteredDocs);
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

      final profiles = <AmityProfile>[];
      final sameCampusProfiles = <AmityProfile>[];
      final sameYearProfiles = <AmityProfile>[];
      final otherProfiles = <AmityProfile>[];

      // Phase-2: Get soulmate UID to filter out
      final soulmateUid = await _soulmateGuessService.getSoulmateUid();

      for (var doc in snapshot.docs) {
        if (doc.id == currentUid) continue; // Skip self
        
        // Phase-2: Skip soulmate if exists and not permanently revealed
        if (soulmateUid != null && doc.id == soulmateUid) continue;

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

