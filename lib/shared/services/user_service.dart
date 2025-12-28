import 'package:cloud_firestore/cloud_firestore.dart';
import '../../features/profile/models/profile_model.dart';
import 'auth_service.dart';

/// Service for managing user data in Firestore
class UserService {
  static final UserService _instance = UserService._internal();
  factory UserService() => _instance;
  UserService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();

  /// Collection reference for users
  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      _firestore.collection('users');

  /// Get current user's Firestore document
  DocumentReference<Map<String, dynamic>>? get currentUserDoc {
    final uid = _authService.currentUser?.uid;
    if (uid == null) return null;
    return _usersCollection.doc(uid);
  }

  /// Helper function to calculate interestedIn based on gender
  /// Returns opposite gender: male -> female, female -> male
  /// Fail-safe: defaults to "female" if gender is missing or invalid
  String _calculateInterestedIn(String? gender) {
    if (gender == null) return 'female';
    final normalizedGender = gender.toLowerCase().trim();
    if (normalizedGender == 'male') return 'female';
    if (normalizedGender == 'female') return 'male';
    // Fail-safe: default to female if gender is invalid
    return 'female';
  }

  /// Create or update user document in Firestore
  Future<void> createOrUpdateUser({
    required String uid,
    required String phoneNumber,
    String? email,
    String? name,
    String? gender,
    String? branch,
    String? year,
    String? bio,
    String? profilePhotoUrl,
    List<String>? interests,
  }) async {
    try {
      final userDoc = _usersCollection.doc(uid);
      final userData = <String, dynamic>{
        'uid': uid,
        'phoneNumber': phoneNumber,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (email != null) userData['email'] = email;
      if (name != null) userData['name'] = name;
      
      // If gender is provided, set gender, interestedIn, campus, and amityVerified
      if (gender != null) {
        final normalizedGender = gender.toLowerCase().trim();
        userData['gender'] = normalizedGender;
        userData['interestedIn'] = _calculateInterestedIn(normalizedGender);
        userData['campus'] = 'Amity'; // Always set to "Amity" as default
        userData['amityVerified'] = true; // Always set to true for Phase-1 testing
      }
      
      if (branch != null) userData['branch'] = branch;
      if (year != null) userData['year'] = year;
      if (bio != null) userData['bio'] = bio;
      if (profilePhotoUrl != null) userData['profilePhotoUrl'] = profilePhotoUrl;
      if (interests != null) userData['interests'] = interests;

      // Check if document exists
      final docSnapshot = await userDoc.get();
      if (!docSnapshot.exists) {
        // New user - set createdAt
        userData['createdAt'] = FieldValue.serverTimestamp();
        userData['lastActiveAt'] = FieldValue.serverTimestamp();
        // If gender wasn't provided, set defaults for new users
        if (gender == null) {
          userData['amityVerified'] = true; // Always set to true for Phase-1 testing
          userData['campus'] = 'Amity'; // Always set to "Amity" as default
        }
      } else {
        // Existing user - update lastActiveAt
        userData['lastActiveAt'] = FieldValue.serverTimestamp();
      }

      await userDoc.set(userData, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Failed to save user data: ${e.toString()}');
    }
  }

  /// Get user document by UID
  Future<Map<String, dynamic>?> getUserData(String uid) async {
    try {
      final doc = await _usersCollection.doc(uid).get();
      if (!doc.exists) return null;
      return doc.data();
    } catch (e) {
      throw Exception('Failed to fetch user data: ${e.toString()}');
    }
  }

  /// Get current user's data
  Future<Map<String, dynamic>?> getCurrentUserData() async {
    final uid = _authService.currentUser?.uid;
    if (uid == null) return null;
    return getUserData(uid);
  }

  /// Get stream of current user's Firestore document
  /// Returns null if no user is authenticated
  /// This stream automatically updates when the document changes in Firestore
  Stream<DocumentSnapshot<Map<String, dynamic>>>? getCurrentUserStream() {
    final userDoc = currentUserDoc;
    if (userDoc == null) return null;
    return userDoc.snapshots();
  }

  /// Update user's Amity verification status
  Future<void> updateAmityVerificationStatus(bool isVerified) async {
    final userDoc = currentUserDoc;
    if (userDoc == null) {
      throw Exception('No authenticated user');
    }

    try {
      await userDoc.update({
        'amityVerified': isVerified,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to update verification status: ${e.toString()}');
    }
  }

  /// Convert Firestore document to AmityProfile
  AmityProfile? documentToProfile(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null) return null;

    final photoUrls = (data['photoUrls'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList() ??
        [];
    
    // Check photoUrl first (from saveUserProfile), then profilePhotoUrl, then photoUrls
    final imageUrl = data['photoUrl']?.toString() ?? 
                    data['profilePhotoUrl']?.toString() ?? 
                    (photoUrls.isNotEmpty ? photoUrls.first : '');

    // Handle both 'branch' and 'course' fields (course is from saveUserProfile)
    final branch = data['course']?.toString() ?? 
                  data['branch']?.toString() ?? '';

    return AmityProfile(
      id: doc.id,
      name: data['name']?.toString() ?? 'Amity Student',
      branch: branch,
      year: data['year']?.toString() ?? '',
      imageUrl: imageUrl,
      photoUrls: photoUrls,
      bio: data['bio']?.toString() ?? '',
      interests: (data['interests'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      isRecommended: data['isRecommended'] == true,
      isSelf: false,
    );
  }

  /// Update profile photo URLs
  Future<void> updateProfilePhotos(List<String> photoUrls) async {
    final userDoc = currentUserDoc;
    if (userDoc == null) {
      throw Exception('No authenticated user');
    }

    try {
      await userDoc.update({
        'photoUrls': photoUrls,
        'profilePhotoUrl': photoUrls.isNotEmpty ? photoUrls.first : '',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to update photos: ${e.toString()}');
    }
  }

  /// Update user profile fields
  Future<void> updateProfile({
    String? name,
    String? branch,
    String? year,
    String? bio,
    List<String>? interests,
  }) async {
    final userDoc = currentUserDoc;
    if (userDoc == null) {
      throw Exception('No authenticated user');
    }

    try {
      final updates = <String, dynamic>{
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (name != null) updates['name'] = name;
      if (branch != null) updates['branch'] = branch;
      if (year != null) updates['year'] = year;
      if (bio != null) updates['bio'] = bio;
      if (interests != null) updates['interests'] = interests;

      await userDoc.update(updates);
    } catch (e) {
      throw Exception('Failed to update profile: ${e.toString()}');
    }
  }

  /// Save complete user profile to Firestore (for onboarding completion)
  /// This method stores all profile fields in a well-structured document
  /// Uses merge:true to preserve existing fields
  Future<void> saveUserProfile({
    required String uid,
    required String name,
    required String email,
    required String phone,
    required String gender,
    required String interestedIn,
    required String campus,
    required String course,
    required String year,
    required String bio,
    required List<String> interests,
    required String photoUrl,
  }) async {
    try {
      final userDoc = _usersCollection.doc(uid);
      final userData = <String, dynamic>{
        "uid": uid,
        "name": name,
        "email": email,
        "phone": phone,
        "gender": gender.toLowerCase(),
        "interestedIn": interestedIn.toLowerCase(),
        "campus": campus,
        "course": course,
        "year": year,
        "bio": bio,
        "interests": interests,
        "photoUrl": photoUrl,
        "amityVerified": true,
        "updatedAt": FieldValue.serverTimestamp(),
      };

      // Only set createdAt if document doesn't exist
      final docSnapshot = await userDoc.get();
      if (!docSnapshot.exists) {
        userData["createdAt"] = FieldValue.serverTimestamp();
      }

      await userDoc.set(userData, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Failed to save user profile: ${e.toString()}');
    }
  }

  /// Save profile setup data after gender selection
  Future<void> saveProfileSetup({
    required String uid,
    required String name,
    required String email,
    required String gender,
    required List<String> photos,
    required String course,
    required String branch,
    required String year,
    required String age,
    required String about,
    required List<String> interests,
  }) async {
    try {
      final userDoc = _usersCollection.doc(uid);
      
      // Get existing data to preserve phoneNumber
      final docSnapshot = await userDoc.get();
      final existingData = docSnapshot.data();
      
      // Normalize gender and calculate interestedIn
      final normalizedGender = gender.toLowerCase().trim();
      final interestedIn = _calculateInterestedIn(normalizedGender);
      
      final userData = <String, dynamic>{
        'uid': uid,
        'name': name,
        'email': email,
        'gender': normalizedGender,
        'interestedIn': interestedIn,
        'campus': 'Amity', // Always set to "Amity" as default
        'photos': photos,
        'photoUrls': photos, // Also store in photoUrls for compatibility
        'profilePhotoUrl': photos.isNotEmpty ? photos.first : '',
        'course': course,
        'branch': branch,
        'year': year,
        'age': age,
        'about': about,
        'interests': interests,
        'amityVerified': true, // Always set to true for Phase-1 testing
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Preserve phoneNumber if it exists
      if (existingData != null && existingData['phoneNumber'] != null) {
        userData['phoneNumber'] = existingData['phoneNumber'];
      }

      // Only set createdAt if document doesn't exist
      if (!docSnapshot.exists) {
        userData['createdAt'] = FieldValue.serverTimestamp();
        userData['lastActiveAt'] = FieldValue.serverTimestamp();
      } else {
        userData['lastActiveAt'] = FieldValue.serverTimestamp();
      }

      await userDoc.set(userData, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Failed to save profile setup: ${e.toString()}');
    }
  }

  /// Save soulmate compatibility answers to Firestore
  /// Stores answers in users/{uid}/soulmateData
  Future<void> saveSoulmateAnswers(
    String uid,
    Map<String, int> answers,
  ) async {
    try {
      final userDoc = _usersCollection.doc(uid);
      
      await userDoc.set({
        'soulmateData': {
          'completed': true,
          'answers': answers,
        },
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Failed to save soulmate answers: ${e.toString()}');
    }
  }

  /// Check if user has completed onboarding
  /// Returns true if:
  /// - User document exists in Firestore
  /// - Has basic profile fields (name, gender)
  /// - soulmateData.completed == true
  /// Returns false otherwise (fail-safe: defaults to onboarding)
  Future<bool> hasCompletedOnboarding() async {
    try {
      final userData = await getCurrentUserData();
      if (userData == null) return false;

      // Check if basic profile fields exist
      final hasName = userData['name'] != null && 
                     userData['name'].toString().trim().isNotEmpty;
      final hasGender = userData['gender'] != null && 
                       userData['gender'].toString().trim().isNotEmpty;

      // Check if soulmate data is completed
      final soulmateData = userData['soulmateData'];
      final soulmateCompleted = soulmateData is Map && 
                               soulmateData['completed'] == true;

      // All checks must pass
      return hasName && hasGender && soulmateCompleted;
    } catch (e) {
      // Fail-safe: if any check fails, default to onboarding
      return false;
    }
  }
}

