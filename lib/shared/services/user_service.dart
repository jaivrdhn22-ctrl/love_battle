import 'package:cloud_firestore/cloud_firestore.dart';
import '../../features/profile/models/profile_model.dart';
import '../../features/soulmate/services/soulmate_service.dart';
import 'auth_service.dart';
import 'algorithm_score_service.dart';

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
        // New user - set createdAt and default flags
        userData['createdAt'] = FieldValue.serverTimestamp();
        userData['lastActiveAt'] = FieldValue.serverTimestamp();
        userData['q_completed'] = false;
        userData['home_seen'] = false;
        userData['game_unlocked'] = false;
        userData['soulmateLinkedCount'] = 0;
        userData['showInDiscover'] = true; // Default: show in discover
        userData['profilePaused'] = false; // Default: profile not paused
        userData['onboardingStep'] = 'gender'; // Default onboarding step
        userData['faceVerified'] = false;
        // If gender wasn't provided, set defaults for new users
        if (gender == null) {
          userData['amityVerified'] = true; // Always set to true for Phase-1 testing
          userData['campus'] = 'Amity'; // Always set to "Amity" as default
        }
      } else {
        // Existing user - update lastActiveAt and ensure flags exist
        userData['lastActiveAt'] = FieldValue.serverTimestamp();
        // Ensure flags exist with defaults if missing
        final existingData = docSnapshot.data();
        if (existingData != null) {
          if (!existingData.containsKey('q_completed')) {
            userData['q_completed'] = false;
          }
          if (!existingData.containsKey('home_seen')) {
            userData['home_seen'] = false;
          }
          if (!existingData.containsKey('game_unlocked')) {
            userData['game_unlocked'] = false;
          }
          if (!existingData.containsKey('soulmateLinkedCount')) {
            userData['soulmateLinkedCount'] = 0;
          }
          if (!existingData.containsKey('showInDiscover')) {
            userData['showInDiscover'] = true;
          }
          if (!existingData.containsKey('profilePaused')) {
            userData['profilePaused'] = false;
          }
          if (!existingData.containsKey('faceVerified')) {
            userData['faceVerified'] = false;
          }
        }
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

    final photoUrls = (data['photoUrls'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList() ??
        [];
    
    // Use only photoUrls as the source of truth
    final imageUrl = photoUrls.isNotEmpty ? photoUrls.first : '';

    // Handle both 'branch' and 'course' fields (course is from saveUserProfile)
    final branch = data['course']?.toString() ?? 
                  data['branch']?.toString() ?? '';

    // Handle both 'about' and 'bio' fields (about is from saveProfileSetup)
    final bio = (data['about'] ?? data['bio'])?.toString().trim() ?? '';

    return AmityProfile(
      id: doc.id,
      name: data['name']?.toString() ?? 'Amity Student',
      branch: branch,
      year: data['year']?.toString() ?? '',
      imageUrl: imageUrl,
      photoUrls: photoUrls,
      bio: bio,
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
        userData['q_completed'] = false;
        userData['home_seen'] = false;
        userData['game_unlocked'] = false;
        userData['soulmateLinkedCount'] = 0;
        userData['showInDiscover'] = true; // Default: show in discover
        userData['profilePaused'] = false; // Default: profile not paused
      } else {
        // Ensure flags exist with defaults if missing
        final existingData = docSnapshot.data();
        if (existingData != null) {
          if (!existingData.containsKey('q_completed')) {
            userData['q_completed'] = false;
          }
          if (!existingData.containsKey('home_seen')) {
            userData['home_seen'] = false;
          }
          if (!existingData.containsKey('game_unlocked')) {
            userData['game_unlocked'] = false;
          }
          if (!existingData.containsKey('soulmateLinkedCount')) {
            userData['soulmateLinkedCount'] = 0;
          }
          if (!existingData.containsKey('showInDiscover')) {
            userData['showInDiscover'] = true;
          }
          if (!existingData.containsKey('profilePaused')) {
            userData['profilePaused'] = false;
          }
        }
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
        userData['q_completed'] = false;
        userData['home_seen'] = false;
        userData['game_unlocked'] = false;
        userData['soulmateLinkedCount'] = 0;
        userData['showInDiscover'] = true; // Default: show in discover
        userData['profilePaused'] = false; // Default: profile not paused
        userData['faceVerified'] = false;
      } else {
        userData['lastActiveAt'] = FieldValue.serverTimestamp();
        // Ensure flags exist with defaults if missing
        final existingData = docSnapshot.data();
        if (existingData != null) {
          if (!existingData.containsKey('q_completed')) {
            userData['q_completed'] = false;
          }
          if (!existingData.containsKey('home_seen')) {
            userData['home_seen'] = false;
          }
          if (!existingData.containsKey('game_unlocked')) {
            userData['game_unlocked'] = false;
          }
          if (!existingData.containsKey('soulmateLinkedCount')) {
            userData['soulmateLinkedCount'] = 0;
          }
          if (!existingData.containsKey('showInDiscover')) {
            userData['showInDiscover'] = true;
          }
          if (!existingData.containsKey('profilePaused')) {
            userData['profilePaused'] = false;
          }
          if (!existingData.containsKey('faceVerified')) {
            userData['faceVerified'] = false;
          }
        }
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
        'onboardingStep': 'completed'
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
}

