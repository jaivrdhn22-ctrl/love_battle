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
          .where('isAmityVerified', isEqualTo: true)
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
          .where('isAmityVerified', isEqualTo: true)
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
          .where('isAmityVerified', isEqualTo: true)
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
}

