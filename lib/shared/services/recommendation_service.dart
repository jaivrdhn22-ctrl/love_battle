import 'package:cloud_firestore/cloud_firestore.dart';
import '../../features/profile/models/profile_model.dart';
import 'auth_service.dart';
import 'user_service.dart';

/// Service for fetching recommended profiles based on Phase-1 logic
class RecommendationService {
  static final RecommendationService _instance = RecommendationService._internal();
  factory RecommendationService() => _instance;
  RecommendationService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();

  /// Get recommended profiles for female users
  /// Returns verified male profiles (limit 6 for "Recommended for You")
  Future<List<AmityProfile>> getRecommendedForFemale({int limit = 6}) async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return [];

      // Fetch verified male profiles
      final querySnapshot = await _firestore
          .collection('users')
          .where('gender', isEqualTo: 'male')
          .where('amityVerified', isEqualTo: true)
          .limit(limit)
          .get();

      final profiles = <AmityProfile>[];
      for (var doc in querySnapshot.docs) {
        if (doc.id == currentUid) continue; // Skip self
        final profile = _userService.documentToProfile(doc);
        if (profile != null) {
          profiles.add(profile);
        }
      }

      return profiles;
    } catch (e) {
      throw Exception('Failed to fetch recommendations: ${e.toString()}');
    }
  }

  /// Get all verified male profiles for female users ("View More")
  Future<List<AmityProfile>> getAllVerifiedMales() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return [];

      final querySnapshot = await _firestore
          .collection('users')
          .where('gender', isEqualTo: 'male')
          .where('amityVerified', isEqualTo: true)
          .get();

      final profiles = <AmityProfile>[];
      for (var doc in querySnapshot.docs) {
        if (doc.id == currentUid) continue; // Skip self
        final profile = _userService.documentToProfile(doc);
        if (profile != null) {
          profiles.add(profile);
        }
      }

      return profiles;
    } catch (e) {
      throw Exception('Failed to fetch profiles: ${e.toString()}');
    }
  }

  /// Get verified female profiles for male users (swipe feed)
  Future<List<AmityProfile>> getVerifiedFemales() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return [];

      final querySnapshot = await _firestore
          .collection('users')
          .where('gender', isEqualTo: 'female')
          .where('amityVerified', isEqualTo: true)
          .get();

      final profiles = <AmityProfile>[];
      for (var doc in querySnapshot.docs) {
        if (doc.id == currentUid) continue; // Skip self
        final profile = _userService.documentToProfile(doc);
        if (profile != null) {
          profiles.add(profile);
        }
      }

      return profiles;
    } catch (e) {
      throw Exception('Failed to fetch profiles: ${e.toString()}');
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

    return _firestore
        .collection('users')
        .where('amityVerified', isEqualTo: true)
        .snapshots()
        .asyncMap((snapshot) async {
      // Get current user data to determine opposite gender and preferences
      final currentUserDoc = await _firestore.collection('users').doc(currentUid).get();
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

      for (var doc in snapshot.docs) {
        if (doc.id == currentUid) continue; // Skip self

        final data = doc.data();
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

