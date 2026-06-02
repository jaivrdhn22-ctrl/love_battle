import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../core/constants/app_routes.dart';
import '../../features/profile/models/profile_model.dart';
import '../../features/soulmate/services/soulmate_service.dart';
import 'auth_service.dart';
import 'algorithm_score_service.dart';

/// Canonical Firestore values for `users/{uid}.onboardingStep`.
abstract final class OnboardingSteps {
  static const gender = 'gender';
  static const profile = 'profile';
  static const photos = 'photos';
  static const music = 'music';
  static const interests = 'interests';
  static const questions = 'questions';
  static const completed = 'completed';
}

/// Resolved cold-start / resume destination for a partially onboarded user.
class OnboardingRouteResult {
  final String route;
  final Object? arguments;

  const OnboardingRouteResult(this.route, [this.arguments]);
}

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

  /// True when [gender] was already saved on the user document.
  static bool isGenderLocked(Map<String, dynamic>? data) {
    if (data == null) return false;
    final gender = data['gender']?.toString().trim();
    return gender != null && gender.isNotEmpty;
  }

  void _applyGenderFieldsIfUnset(
    Map<String, dynamic> userData,
    String gender,
    Map<String, dynamic>? existingData,
  ) {
    if (isGenderLocked(existingData)) return;
    final normalizedGender = gender.toLowerCase().trim();
    userData['gender'] = normalizedGender;
    userData['interestedIn'] = _calculateInterestedIn(normalizedGender);
    userData['campus'] = 'Amity';
    userData['amityVerified'] = true;
  }

  /// Ensure default flags exist in user document
  /// Returns map of flags to set if missing
  Map<String, dynamic> _getDefaultFlags() {
    return {
      'q_completed': false,
      'home_seen': false,
      'game_unlocked': false,
      'soulmateLinkedCount': 0,
      'showInDiscover': true,
      'profilePaused': false,
      'faceVerified': false,
    };
  }

  /// Merge default flags into userData if missing from existingData
  void _ensureDefaultFlags(Map<String, dynamic> userData, Map<String, dynamic>? existingData) {
    final defaults = _getDefaultFlags();
    if (existingData != null) {
      for (final entry in defaults.entries) {
        if (!existingData.containsKey(entry.key)) {
          userData[entry.key] = entry.value;
        }
      }
    }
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

      if (branch != null) userData['branch'] = branch;
      if (year != null) userData['year'] = year;
      if (bio != null) userData['bio'] = bio;
      if (profilePhotoUrl != null) userData['profilePhotoUrl'] = profilePhotoUrl;
      if (interests != null) userData['interests'] = interests;

      final docSnapshot = await userDoc.get();
      final existingData = docSnapshot.data();

      // Gender / interestedIn are write-once; only set when not already stored.
      if (gender != null) {
        _applyGenderFieldsIfUnset(userData, gender, existingData);
      }
      
      if (!docSnapshot.exists) {
        // New user - set createdAt and default flags
        userData['createdAt'] = FieldValue.serverTimestamp();
        userData['lastActiveAt'] = FieldValue.serverTimestamp();
        userData['onboardingStep'] = OnboardingSteps.gender;
        userData['isPremium'] = false;
        userData['plan'] = 'free';
        userData['premiumExpiry'] = null;
        userData.addAll(_getDefaultFlags());
        // If gender wasn't provided, set defaults for new users
        if (gender == null) {
          userData['amityVerified'] = true;
          userData['campus'] = 'Amity';
        }
      } else {
        // Existing user - update lastActiveAt and ensure flags exist
        userData['lastActiveAt'] = FieldValue.serverTimestamp();
        _ensureDefaultFlags(userData, existingData);
      }

      await userDoc.set(userData, SetOptions(merge: true));
      
      // Initialize algo scores if new user
      if (!docSnapshot.exists) {
        final algoService = AlgorithmScoreService();
        await algoService.initializeAlgoScoresIfMissing(uid);
      }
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
    final data = await getUserData(uid);
    
    // Ensure all required flags exist (merge true, default values)
    if (data != null) {
      final userDoc = currentUserDoc;
      if (userDoc != null) {
        final updates = <String, dynamic>{};
        bool needsUpdate = false;
        
        if (!data.containsKey('q_completed')) {
          updates['q_completed'] = false;
          data['q_completed'] = false;
          needsUpdate = true;
        }
        if (!data.containsKey('home_seen')) {
          updates['home_seen'] = false;
          data['home_seen'] = false;
          needsUpdate = true;
        }
        if (!data.containsKey('game_unlocked')) {
          updates['game_unlocked'] = false;
          data['game_unlocked'] = false;
          needsUpdate = true;
        }
        if (!data.containsKey('soulmateLinkedCount')) {
          updates['soulmateLinkedCount'] = 0;
          data['soulmateLinkedCount'] = 0;
          needsUpdate = true;
        }
        if (!data.containsKey('showInDiscover')) {
          updates['showInDiscover'] = true;
          data['showInDiscover'] = true;
          needsUpdate = true;
        }
        if (!data.containsKey('profilePaused')) {
          updates['profilePaused'] = false;
          data['profilePaused'] = false;
          needsUpdate = true;
        }
        
        if (needsUpdate) {
          await userDoc.set(updates, SetOptions(merge: true));
        }
      }
    }
    
    return data;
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

    try {
      // ✅ SINGLE SOURCE OF TRUTH → photos ONLY
      final photos = (data['photos'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList() ??
          [];

      if (photos.isEmpty) return null; // filter broken users

      final imageUrl = photos.first;

      // ✅ STRICT FIELDS (NO FALLBACK CONFUSION)
      final name = data['name']?.toString() ?? 'User';
      final bio = data['bio']?.toString() ?? '';
      final branch = data['branch']?.toString() ?? '';

      // ✅ SAFE MUSIC PARSING
      ProfileMusic? music;
      final rawMusic = data['profileMusic'];

      if (rawMusic is Map<String, dynamic>) {
        try {
          music = ProfileMusic.fromMap(rawMusic);
        } catch (_) {
          music = null;
        }
      }

      return AmityProfile(
        id: doc.id,
        uid: data['uid']?.toString() ?? doc.id,
        name: name,
        branch: branch,
        year: data['year']?.toString() ?? '',
        imageUrl: imageUrl,
        photoUrls: photos,
        bio: bio,
        interests: (data['interests'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            [],
        isRecommended: data['isRecommended'] == true,
        isSelf: false,
        music: music,
      );
    } catch (e) {
      debugPrint("PROFILE PARSE ERROR: $e");
      return null;
    }
  }

  /// Update profile photo URLs
  Future<void> updateProfilePhotos(List<String> photoUrls) async {
    final userDoc = currentUserDoc;
    if (userDoc == null) {
      throw Exception('No authenticated user');
    }

    try {
      await userDoc.update({
        'photos': photoUrls,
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
        "campus": campus,
        "course": course, // Legacy field - maintain for backward compatibility
        "branch": course, // Standardized field - always set when course is provided
        "year": year,
        "bio": bio,
        "interests": interests,
        "photoUrl": photoUrl,
        "amityVerified": true,
        "updatedAt": FieldValue.serverTimestamp(),
      };

      final docSnapshot = await userDoc.get();
      final existingData = docSnapshot.data();

      _applyGenderFieldsIfUnset(userData, gender, existingData);

      if (!docSnapshot.exists) {
        userData["createdAt"] = FieldValue.serverTimestamp();
        userData.addAll(_getDefaultFlags());
      } else {
        _ensureDefaultFlags(userData, existingData);
      }

      await userDoc.set(userData, SetOptions(merge: true));
      
      // Initialize algo scores if new user
      if (!docSnapshot.exists) {
        final algoService = AlgorithmScoreService();
        await algoService.initializeAlgoScoresIfMissing(uid);
      }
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
      
      final userData = <String, dynamic>{
        'uid': uid,
        'name': name,
        'email': email,
        'photos': photos,
        'profilePhotoUrl': photos.isNotEmpty ? photos.first : '',
        'course': course, // Legacy field - maintain for backward compatibility
        'branch': branch.isNotEmpty ? branch : course, // Standardized field
        'year': year,
        'age': age,
        'bio': about,
        'interests': interests,
        'amityVerified': true, // Always set to true for Phase-1 testing
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Preserve phoneNumber if it exists
      if (existingData != null && existingData['phoneNumber'] != null) {
        userData['phoneNumber'] = existingData['phoneNumber'];
      }

      _applyGenderFieldsIfUnset(userData, gender, existingData);

      // Only set createdAt if document doesn't exist
      if (!docSnapshot.exists) {
        userData['createdAt'] = FieldValue.serverTimestamp();
        userData['lastActiveAt'] = FieldValue.serverTimestamp();
        userData.addAll(_getDefaultFlags());
      } else {
        userData['lastActiveAt'] = FieldValue.serverTimestamp();
        _ensureDefaultFlags(userData, existingData);
      }

      await userDoc.set(userData, SetOptions(merge: true));
      
      // Initialize algo scores if new user
      if (!docSnapshot.exists) {
        final algoService = AlgorithmScoreService();
        await algoService.initializeAlgoScoresIfMissing(uid);
      }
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
      
      // Update both q_completed and onboardingStep together ALWAYS
      await userDoc.set({
        'q_completed': true,
        'onboardingStep': OnboardingSteps.completed,
      }, SetOptions(merge: true));
      
      // Link permanent soulmates after saving answers
      await _linkPermanentSoulmates(uid);

      // 💎 Update soulmate count instantly after quiz completion
      try {
        await updateSoulmateLinkedCount();
      } catch (_) {
        // Silent fail-safe
      }
    } catch (e) {
      throw Exception('Failed to save soulmate answers: ${e.toString()}');
    }
  }

  /// Stamp the screen the user is actively viewing so cold-start resume works
  /// even if the app is killed before tapping Continue.
  Future<void> persistOnboardingStep(String step) async {
    final userDoc = currentUserDoc;
    if (userDoc == null) return;

    try {
      final existing = await userDoc.get();
      final data = existing.data();
      if (data?['q_completed'] == true ||
          data?['onboardingStep'] == OnboardingSteps.completed) {
        return;
      }

      await userDoc.set({
        'onboardingStep': step,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[UserService] persistOnboardingStep($step) failed: $e');
      }
    }
  }

  static int _onboardingStepIndex(String? step) {
    switch (step) {
      case OnboardingSteps.gender:
        return 0;
      case OnboardingSteps.profile:
        return 1;
      case OnboardingSteps.photos:
        return 2;
      case OnboardingSteps.music:
        return 3;
      case OnboardingSteps.interests:
        return 4;
      case OnboardingSteps.questions:
        return 5;
      default:
        return -1;
    }
  }

  static bool _hasProfilePhotos(Map<String, dynamic> userData) {
    final photos = (userData['photos'] as List<dynamic>?)
        ?.map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final profilePhotoUrl = userData['profilePhotoUrl']?.toString();
    return (photos != null && photos.isNotEmpty) ||
        (profilePhotoUrl != null && profilePhotoUrl.isNotEmpty);
  }

  /// Earliest required onboarding step inferred from profile data alone.
  /// Music is optional and is never inferred here.
  static String inferRequiredOnboardingStep(Map<String, dynamic> userData) {
    final gender = userData['gender']?.toString().trim();
    if (gender == null || gender.isEmpty) {
      return OnboardingSteps.gender;
    }

    final name = userData['name']?.toString().trim();
    final branch = userData['branch']?.toString().trim() ??
        userData['course']?.toString().trim();
    if (name == null ||
        name.isEmpty ||
        branch == null ||
        branch.isEmpty) {
      return OnboardingSteps.profile;
    }

    if (!_hasProfilePhotos(userData)) {
      return OnboardingSteps.photos;
    }

    final interestsCompleted = userData['interestsCompleted'] == true;
    final interests = userData['interests'] as List<dynamic>?;
    if (!interestsCompleted &&
        (interests == null || interests.length < 3)) {
      return OnboardingSteps.interests;
    }

    return OnboardingSteps.questions;
  }

  /// Single source of truth for onboarding resume routing.
  static String resolveOnboardingStep(Map<String, dynamic> userData) {
    if (userData['q_completed'] == true ||
        userData['onboardingStep'] == OnboardingSteps.completed) {
      return OnboardingSteps.completed;
    }

    final storedStep = userData['onboardingStep']?.toString();
    if (storedStep == OnboardingSteps.music) {
      return OnboardingSteps.music;
    }

    final requiredStep = inferRequiredOnboardingStep(userData);
    final storedIdx = _onboardingStepIndex(storedStep);
    final requiredIdx = _onboardingStepIndex(requiredStep);

    if (storedStep != null && storedIdx >= 0) {
      if (requiredIdx >= 0 && requiredIdx < storedIdx) {
        return requiredStep;
      }
      if (isGenderLocked(userData) && storedStep == OnboardingSteps.gender) {
        return requiredStep == OnboardingSteps.gender
            ? OnboardingSteps.profile
            : requiredStep;
      }
      return storedStep;
    }

    return requiredStep;
  }

  /// Map resolved onboarding step → app route (+ optional args).
  static OnboardingRouteResult resolveOnboardingRoute(
    Map<String, dynamic> userData,
  ) {
    final gender = userData['gender']?.toString() ?? 'female';
    final step = resolveOnboardingStep(userData);

    switch (step) {
      case OnboardingSteps.completed:
        return OnboardingRouteResult(AppRoutes.home, gender);
      case OnboardingSteps.gender:
        if (isGenderLocked(userData)) {
          return const OnboardingRouteResult(AppRoutes.profileSetup);
        }
        return const OnboardingRouteResult(AppRoutes.genderSelection);
      case OnboardingSteps.profile:
        return const OnboardingRouteResult(AppRoutes.profileSetup);
      case OnboardingSteps.photos:
        return const OnboardingRouteResult(AppRoutes.photoUploadPremium);
      case OnboardingSteps.music:
        return const OnboardingRouteResult(AppRoutes.profileMusicOnboarding);
      case OnboardingSteps.interests:
        return const OnboardingRouteResult(AppRoutes.interests);
      case OnboardingSteps.questions:
        return const OnboardingRouteResult(AppRoutes.soulmateQuestions);
      default:
        return OnboardingRouteResult(AppRoutes.home, gender);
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

  /// Derive and update soulmateLinkedCount from existing soulmateData.completed == true
  /// Counts ALL users with >= 80% compatibility (not just matches)
  /// Called on every login and after onboarding
  /// Detects new soulmates and unlocks game if count increases
  Future<void> updateSoulmateLinkedCount() async {
    try {
      final uid = _authService.currentUser?.uid;
      if (uid == null) return;

      final userData = await getCurrentUserData();
      if (userData == null) return;

      // Check if user has completed soulmateData
      final soulmateData = userData['soulmateData'];
      if (soulmateData == null || soulmateData is! Map) {
        // No soulmate data - set count to 0
        final userDoc = currentUserDoc;
        if (userDoc != null) {
          await userDoc.set({
            'soulmateLinkedCount': 0,
          }, SetOptions(merge: true));
        }
        return;
      }

      final soulmateCompleted = soulmateData['completed'] == true;
      if (!soulmateCompleted) {
        // Not completed - set count to 0
        final userDoc = currentUserDoc;
        if (userDoc != null) {
          await userDoc.set({
            'soulmateLinkedCount': 0,
          }, SetOptions(merge: true));
        }
        return;
      }

      // Get current count before update
      final oldCount = userData['soulmateLinkedCount'] as int? ?? 0;

      // Get current user's gender to filter opposite gender users
      final currentGender = userData['gender']?.toString().toLowerCase() ?? '';
      if (currentGender.isEmpty) {
        // No gender set - set count to 0
        final userDoc = currentUserDoc;
        if (userDoc != null) {
          await userDoc.set({
            'soulmateLinkedCount': 0,
          }, SetOptions(merge: true));
        }
        return;
      }

      // Determine opposite gender
      final oppositeGender = currentGender == 'female' ? 'male' : 'female';

      // Fetch ALL verified users of opposite gender (not just matches)
      final querySnapshot = await _usersCollection
          .where('gender', isEqualTo: oppositeGender)
          .where('amityVerified', isEqualTo: true)
          .limit(500) // Limit for performance
          .get();

      // Calculate compatibility for all users in parallel
      int count = 0;
      final compatibilityFutures = <Future<void>>[];

      for (var doc in querySnapshot.docs) {
        if (doc.id == uid) continue; // Skip self

        final future = SoulmateService.getCompatibility(uid, doc.id)
            .then((compatibility) {
          if (compatibility >= 80) {
            count++;
          }
        }).catchError((_) {
          // Skip on error
        });

        compatibilityFutures.add(future);
      }

      // Wait for all compatibility calculations to complete
      await Future.wait(compatibilityFutures);

      // Check if new soulmate was added (count increased)
      final newSoulmateAdded = count > oldCount;

      // Update user document with derived count
      final userDoc = currentUserDoc;
      if (userDoc != null) {
        final updates = <String, dynamic>{
          'soulmateLinkedCount': count,
        };

        // If new soulmate added and user has seen Home, unlock game
        if (newSoulmateAdded) {
          final homeSeen = userData['home_seen'] as bool? ?? false;
          if (homeSeen) {
            updates['game_unlocked'] = true;
          }
        }

        await userDoc.set(updates, SetOptions(merge: true));
      }
    } catch (e) {
      // Fail-safe: silently ignore errors
    }
  }

  /// Update user's profile music
  /// Updates the profileMusic field in the users collection
  Future<void> updateProfileMusic(ProfileMusic music) async {
    final userDoc = currentUserDoc;
    if (userDoc == null) {
      throw Exception('No authenticated user');
    }

    try {
      final musicMap = {
        'trackId': music.trackId,
        'title': music.title,
        'artist': music.artist,
        'previewUrl': music.previewUrl,
        'imageUrl': music.imageUrl,
        'startMs': music.startMs ?? 0,
        'durationMs': music.durationMs ?? 15000,
        'addedAt': FieldValue.serverTimestamp(),
      };

      await userDoc.set({
        'profileMusic': musicMap,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

    } catch (e) {
      debugPrint('Failed to update profile music: ${e.toString()}');
      throw Exception('Failed to update profile music: ${e.toString()}');
    }
  }

  /// Link permanent soulmates for a user
  /// Finds opposite gender users with >= 80% compatibility and stores them permanently
  Future<void> _linkPermanentSoulmates(String uid) async {
    try {
      // Get current user data
      final userData = await getUserData(uid);
      if (userData == null) return;

      // Get gender
      final currentGender = userData['gender']?.toString().toLowerCase() ?? '';
      if (currentGender.isEmpty) return;

      // Determine opposite gender
      final oppositeGender = currentGender == 'female' ? 'male' : 'female';

      // Find opposite gender users
      final querySnapshot = await _usersCollection
          .where('gender', isEqualTo: oppositeGender)
          .where('amityVerified', isEqualTo: true)
          .limit(500)
          .get();

      // Get existing soulmate connections
      final userDoc = _usersCollection.doc(uid);
      final existingDoc = await userDoc.get();
      final existingData = existingDoc.data();
      final existingConnections = (existingData?['soulmateConnections'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toSet() ?? <String>{};

      // Track new soulmates
      final newSoulmates = <String>[];
      final compatibilityFutures = <Future<void>>[];

      // Calculate compatibility for each user
      for (var doc in querySnapshot.docs) {
        if (doc.id == uid) continue; // Skip self
        if (existingConnections.contains(doc.id)) continue; // Skip already linked

        final future = SoulmateService.getCompatibility(uid, doc.id)
            .then((compatibility) {
          if (compatibility >= 80) {
            newSoulmates.add(doc.id);
          }
        }).catchError((_) {
          // Skip on error
        });

        compatibilityFutures.add(future);
      }

      // Wait for all compatibility calculations
      await Future.wait(compatibilityFutures);

      // Update soulmate connections if new ones found
      if (newSoulmates.isNotEmpty) {
        final updates = <String, dynamic>{};
        
        // Add new soulmates using arrayUnion (prevents duplicates)
        for (final soulmateUid in newSoulmates) {
          await userDoc.set({
            'soulmateConnections': FieldValue.arrayUnion([soulmateUid]),
          }, SetOptions(merge: true));
          
          // Also add current user to other user's connections
          final otherUserDoc = _usersCollection.doc(soulmateUid);
          await otherUserDoc.set({
            'soulmateConnections': FieldValue.arrayUnion([uid]),
          }, SetOptions(merge: true));
        }

        // Get updated count
        final updatedDoc = await userDoc.get();
        final updatedData = updatedDoc.data();
        final updatedConnections = (updatedData?['soulmateConnections'] as List<dynamic>?)
            ?.length ?? 0;

        // Update count from DB
        updates['soulmateLinkedCount'] = updatedConnections;

        // Check if count increased and unlock game
        final oldCount = existingConnections.length;
        if (updatedConnections > oldCount) {
          updates['game_unlocked'] = true;
        }

        // Apply updates
        if (updates.isNotEmpty) {
          await userDoc.set(updates, SetOptions(merge: true));
        }
      }
    } catch (e) {
      // Fail-safe: silently ignore errors to prevent crashes
    }
  }

  /// Get profiles by list of user IDs
  /// Uses whereIn with document IDs, limited to first 10 (Firestore whereIn limit safety)
  /// Returns empty list if userIds is empty or on failure
  Future<List<AmityProfile>> getProfilesByIds(List<String> userIds) async {
    if (userIds.isEmpty) return [];

    try {
      final limitedIds = userIds.take(10).toList();
      final querySnapshot = await _usersCollection
          .where(FieldPath.documentId, whereIn: limitedIds)
          .get();

      return querySnapshot.docs
          .map((doc) => documentToProfile(doc))
          .whereType<AmityProfile>()
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch profiles by IDs: ${e.toString()}');
    }
  }
}