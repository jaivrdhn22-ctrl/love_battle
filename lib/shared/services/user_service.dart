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
  static const prompts = 'prompts';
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
  String _calculateInterestedIn(String? gender) {
    if (gender == null) return 'female';
    final normalizedGender = gender.toLowerCase().trim();
    if (normalizedGender == 'male') return 'female';
    if (normalizedGender == 'female') return 'male';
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

      if (gender != null) {
        _applyGenderFieldsIfUnset(userData, gender, existingData);
      }
      
      if (!docSnapshot.exists) {
        userData['createdAt'] = FieldValue.serverTimestamp();
        userData['lastActiveAt'] = FieldValue.serverTimestamp();
        userData['onboardingStep'] = OnboardingSteps.gender;
        userData['isPremium'] = false;
        userData['plan'] = 'free';
        userData['premiumExpiry'] = null;
        userData.addAll(_getDefaultFlags());
        if (gender == null) {
          userData['amityVerified'] = true;
          userData['campus'] = 'Amity';
        }
      } else {
        userData['lastActiveAt'] = FieldValue.serverTimestamp();
        _ensureDefaultFlags(userData, existingData);
      }

      await userDoc.set(userData, SetOptions(merge: true));
      
      if (!docSnapshot.exists) {
        final algoService = AlgorithmScoreService();
        await algoService.initializeAlgoScoresIfMissing(uid);
      }
    } catch (e) {
      throw Exception('Failed to save user data: ${e.toString()}');
    }
  }

  Future<Map<String, dynamic>?> getUserData(String uid) async {
    try {
      final doc = await _usersCollection.doc(uid).get();
      if (!doc.exists) return null;
      return doc.data();
    } catch (e) {
      throw Exception('Failed to fetch user data: ${e.toString()}');
    }
  }

  Future<Map<String, dynamic>?> getCurrentUserData() async {
    final uid = _authService.currentUser?.uid;
    if (uid == null) return null;
    final data = await getUserData(uid);
    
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

  Stream<DocumentSnapshot<Map<String, dynamic>>>? getCurrentUserStream() {
    final userDoc = currentUserDoc;
    if (userDoc == null) return null;
    return userDoc.snapshots();
  }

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

  AmityProfile? documentToProfile(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null) return null;

    try {
      final profile = AmityProfile.fromMap(doc.id, data);
      
      // Temporary Hotfix Debug Logging
      if (kDebugMode) {
        debugPrint('HOTFIX PROFILE PARSE: ${doc.id}');
        debugPrint('Resolved Photos: ${profile.validPhotoCount}');
        debugPrint('Raw Photos: ${data['photos']}');
        debugPrint('Raw PhotoUrls: ${data['photoUrls']}');
        debugPrint('Raw PhotoUrl: ${data['photoUrl']}');
      }

      if (profile.validPhotoCount == 0) {
        debugPrint('CRITICAL: Profile ${doc.id} has 0 valid photos!');
        return null; // Filter broken users
      }

      return profile;
    } catch (e) {
      debugPrint("PROFILE PARSE ERROR: $e");
      return null;
    }
  }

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
        "course": course,
        "branch": course,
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
      
      if (!docSnapshot.exists) {
        final algoService = AlgorithmScoreService();
        await algoService.initializeAlgoScoresIfMissing(uid);
      }
    } catch (e) {
      throw Exception('Failed to save user profile: ${e.toString()}');
    }
  }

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
      final docSnapshot = await userDoc.get();
      final existingData = docSnapshot.data();
      
      final userData = <String, dynamic>{
        'uid': uid,
        'name': name,
        'email': email,
        'photos': photos,
        'profilePhotoUrl': photos.isNotEmpty ? photos.first : '',
        'course': course,
        'branch': branch.isNotEmpty ? branch : course,
        'year': year,
        'age': age,
        'bio': about,
        'interests': interests,
        'amityVerified': true,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (existingData != null && existingData['phoneNumber'] != null) {
        userData['phoneNumber'] = existingData['phoneNumber'];
      }

      _applyGenderFieldsIfUnset(userData, gender, existingData);

      if (!docSnapshot.exists) {
        userData['createdAt'] = FieldValue.serverTimestamp();
        userData['lastActiveAt'] = FieldValue.serverTimestamp();
        userData.addAll(_getDefaultFlags());
      } else {
        userData['lastActiveAt'] = FieldValue.serverTimestamp();
        _ensureDefaultFlags(userData, existingData);
      }

      await userDoc.set(userData, SetOptions(merge: true));
      
      if (!docSnapshot.exists) {
        final algoService = AlgorithmScoreService();
        await algoService.initializeAlgoScoresIfMissing(uid);
      }
    } catch (e) {
      throw Exception('Failed to save profile setup: ${e.toString()}');
    }
  }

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
      
      await userDoc.set({
        'q_completed': true,
        'onboardingStep': OnboardingSteps.completed,
      }, SetOptions(merge: true));
      
      await _linkPermanentSoulmates(uid);

      try {
        await updateSoulmateLinkedCount();
      } catch (_) {}
    } catch (e) {
      throw Exception('Failed to save soulmate answers: ${e.toString()}');
    }
  }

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
      case OnboardingSteps.prompts:
        return 4;
      case OnboardingSteps.interests:
        return 5;
      case OnboardingSteps.questions:
        return 6;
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
    final photoUrl = userData['photoUrl']?.toString();
    return (photos != null && photos.isNotEmpty) ||
        (profilePhotoUrl != null && profilePhotoUrl.isNotEmpty) ||
        (photoUrl != null && photoUrl.isNotEmpty);
  }

  static String inferRequiredOnboardingStep(Map<String, dynamic> userData) {
    final gender = userData['gender']?.toString().trim();
    if (gender == null || gender.isEmpty) return OnboardingSteps.gender;

    final name = userData['name']?.toString().trim();
    final branch = userData['branch']?.toString().trim() ??
        userData['course']?.toString().trim();
    if (name == null || name.isEmpty || branch == null || branch.isEmpty) {
      return OnboardingSteps.profile;
    }

    if (!_hasProfilePhotos(userData)) return OnboardingSteps.photos;

    final interestsCompleted = userData['interestsCompleted'] == true;
    final interests = userData['interests'] as List<dynamic>?;
    if (!interestsCompleted && (interests == null || interests.length < 3)) {
      return OnboardingSteps.interests;
    }

    return OnboardingSteps.questions;
  }

  static String resolveOnboardingStep(Map<String, dynamic> userData) {
    if (userData['q_completed'] == true ||
        userData['onboardingStep'] == OnboardingSteps.completed) {
      return OnboardingSteps.completed;
    }

    final storedStep = userData['onboardingStep']?.toString();
    if (storedStep == OnboardingSteps.music) return OnboardingSteps.music;
    if (storedStep == OnboardingSteps.prompts) return OnboardingSteps.prompts;

    final requiredStep = inferRequiredOnboardingStep(userData);
    final storedIdx = _onboardingStepIndex(storedStep);
    final requiredIdx = _onboardingStepIndex(requiredStep);

    if (storedStep != null && storedIdx >= 0) {
      if (requiredIdx >= 0 && requiredIdx < storedIdx) return requiredStep;
      if (isGenderLocked(userData) && storedStep == OnboardingSteps.gender) {
        return requiredStep == OnboardingSteps.gender
            ? OnboardingSteps.profile
            : requiredStep;
      }
      return storedStep;
    }

    return requiredStep;
  }

  static OnboardingRouteResult resolveOnboardingRoute(
    Map<String, dynamic> userData,
  ) {
    final gender = userData['gender']?.toString() ?? 'female';
    final step = resolveOnboardingStep(userData);

    switch (step) {
      case OnboardingSteps.completed:
        return OnboardingRouteResult(AppRoutes.home, gender);
      case OnboardingSteps.gender:
        if (isGenderLocked(userData)) return const OnboardingRouteResult(AppRoutes.profileSetup);
        return const OnboardingRouteResult(AppRoutes.genderSelection);
      case OnboardingSteps.profile:
        return const OnboardingRouteResult(AppRoutes.profileSetup);
      case OnboardingSteps.photos:
        return const OnboardingRouteResult(AppRoutes.photoUploadPremium);
      case OnboardingSteps.music:
        return const OnboardingRouteResult(AppRoutes.profileMusicOnboarding);
      case OnboardingSteps.prompts:
        return const OnboardingRouteResult(AppRoutes.promptsOnboarding);
      case OnboardingSteps.interests:
        return const OnboardingRouteResult(AppRoutes.interests);
      case OnboardingSteps.questions:
        return const OnboardingRouteResult(AppRoutes.soulmateQuestions);
      default:
        return OnboardingRouteResult(AppRoutes.home, gender);
    }
  }

  Future<void> updateSoulmateLinkedCount() async {
    try {
      final uid = _authService.currentUser?.uid;
      if (uid == null) return;

      final userData = await getCurrentUserData();
      if (userData == null) return;

      final soulmateData = userData['soulmateData'];
      if (soulmateData == null || soulmateData is! Map) {
        final userDoc = currentUserDoc;
        if (userDoc != null) await userDoc.set({'soulmateLinkedCount': 0}, SetOptions(merge: true));
        return;
      }

      final soulmateCompleted = soulmateData['completed'] == true;
      if (!soulmateCompleted) {
        final userDoc = currentUserDoc;
        if (userDoc != null) await userDoc.set({'soulmateLinkedCount': 0}, SetOptions(merge: true));
        return;
      }

      final oldCount = userData['soulmateLinkedCount'] as int? ?? 0;
      final currentGender = userData['gender']?.toString().toLowerCase() ?? '';
      if (currentGender.isEmpty) {
        final userDoc = currentUserDoc;
        if (userDoc != null) await userDoc.set({'soulmateLinkedCount': 0}, SetOptions(merge: true));
        return;
      }

      final oppositeGender = currentGender == 'female' ? 'male' : 'female';
      final querySnapshot = await _usersCollection
          .where('gender', isEqualTo: oppositeGender)
          .where('amityVerified', isEqualTo: true)
          .limit(500)
          .get();

      int count = 0;
      final compatibilityFutures = <Future<void>>[];

      for (var doc in querySnapshot.docs) {
        if (doc.id == uid) continue;
        final future = SoulmateService.getCompatibility(uid, doc.id)
            .then((compatibility) {
          if (compatibility >= 80) count++;
        }).catchError((_) {});
        compatibilityFutures.add(future);
      }

      await Future.wait(compatibilityFutures);
      final newSoulmateAdded = count > oldCount;
      final userDoc = currentUserDoc;
      if (userDoc != null) {
        final updates = <String, dynamic>{'soulmateLinkedCount': count};
        if (newSoulmateAdded) {
          final homeSeen = userData['home_seen'] as bool? ?? false;
          if (homeSeen) updates['game_unlocked'] = true;
        }
        await userDoc.set(updates, SetOptions(merge: true));
      }
    } catch (e) {}
  }

  Future<void> updateProfileMusic(ProfileMusic music) async {
    final userDoc = currentUserDoc;
    if (userDoc == null) throw Exception('No authenticated user');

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
      await userDoc.set({'profileMusic': musicMap, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Failed to update profile music: ${e.toString()}');
      throw Exception('Failed to update profile music: ${e.toString()}');
    }
  }

  Future<void> _linkPermanentSoulmates(String uid) async {
    try {
      final userData = await getUserData(uid);
      if (userData == null) return;
      final currentGender = userData['gender']?.toString().toLowerCase() ?? '';
      if (currentGender.isEmpty) return;
      final oppositeGender = currentGender == 'female' ? 'male' : 'female';
      final querySnapshot = await _usersCollection
          .where('gender', isEqualTo: oppositeGender)
          .where('amityVerified', isEqualTo: true)
          .limit(500)
          .get();
      final userDoc = _usersCollection.doc(uid);
      final existingDoc = await userDoc.get();
      final existingData = existingDoc.data();
      final existingConnections = (existingData?['soulmateConnections'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toSet() ?? <String>{};
      final newSoulmates = <String>[];
      final compatibilityFutures = <Future<void>>[];
      for (var doc in querySnapshot.docs) {
        if (doc.id == uid) continue;
        if (existingConnections.contains(doc.id)) continue;
        final future = SoulmateService.getCompatibility(uid, doc.id)
            .then((compatibility) {
          if (compatibility >= 80) newSoulmates.add(doc.id);
        }).catchError((_) {});
        compatibilityFutures.add(future);
      }
      await Future.wait(compatibilityFutures);
      if (newSoulmates.isNotEmpty) {
        for (final soulmateUid in newSoulmates) {
          await userDoc.set({'soulmateConnections': FieldValue.arrayUnion([soulmateUid])}, SetOptions(merge: true));
          final otherUserDoc = _usersCollection.doc(soulmateUid);
          await otherUserDoc.set({'soulmateConnections': FieldValue.arrayUnion([uid])}, SetOptions(merge: true));
        }
        final updatedDoc = await userDoc.get();
        final updatedData = updatedDoc.data();
        final updatedConnections = (updatedData?['soulmateConnections'] as List<dynamic>?)?.length ?? 0;
        final updates = <String, dynamic>{'soulmateLinkedCount': updatedConnections};
        if (updatedConnections > existingConnections.length) updates['game_unlocked'] = true;
        await userDoc.set(updates, SetOptions(merge: true));
      }
    } catch (e) {}
  }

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
