import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Service for managing algorithm scoring system
/// 
/// Handles:
/// - Initializing algo scores for new users
/// - Tracking user activity
/// - Updating scores based on likes and matches
/// - Ensuring score safety (50-1000 range)
class AlgorithmScoreService {
  static final AlgorithmScoreService _instance = AlgorithmScoreService._internal();
  factory AlgorithmScoreService() => _instance;
  AlgorithmScoreService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  /// Collection reference for users
  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      _firestore.collection('users');

  /// Clamp score to safe range (50-1000)
  int _clampScore(int score) {
    if (score > 1000) return 1000;
    if (score < 50) return 50;
    return score;
  }

  /// Initialize algo scores if missing
  /// Safe: never overwrites existing values
  /// Called when new user is created
  Future<void> initializeAlgoScoresIfMissing(String uid) async {
    if (uid.isEmpty) return;

    try {
      final userDoc = _usersCollection.doc(uid);
      final userSnapshot = await userDoc.get();
      
      if (!userSnapshot.exists) return;

      final userData = userSnapshot.data();
      if (userData == null) return;

      // Check if algo field exists
      if (userData.containsKey('algo')) {
        final algo = userData['algo'];
        if (algo is Map && algo.isNotEmpty) {
          // Algo already exists - don't overwrite
          return;
        }
      }

      // Get user gender for visibilityScore default
      final gender = userData['gender']?.toString().toLowerCase().trim() ?? '';
      final visibilityScore = gender == 'female' ? 900 : 600;

      // Initialize algo scores with defaults
      final algoData = <String, dynamic>{
        'desirabilityScore': 500,
        'activityScore': 500,
        'responseScore': 500,
        'selectivityScore': 500,
        'visibilityScore': visibilityScore,
        'lastActiveAt': FieldValue.serverTimestamp(),
        'swipeCount': 0,
        'rightSwipeCount': 0,
      };

      // Use merge to safely add algo field without overwriting other fields
      await userDoc.set({
        'algo': algoData,
      }, SetOptions(merge: true));
    } catch (e) {
      // Fail-safe: silently ignore errors to prevent crashes
    }
  }

  /// Update user activity when app opens
  /// Increases activityScore by 2 (max 1000)
  /// Updates lastActiveAt
  /// Reduces activityScore if inactive >48h (5 per day, min 100)
  Future<void> updateUserActivity(String uid) async {
    if (uid.isEmpty) return;

    try {
      final userDoc = _usersCollection.doc(uid);
      final userSnapshot = await userDoc.get();
      
      if (!userSnapshot.exists) return;

      final userData = userSnapshot.data();
      if (userData == null) return;

      // Initialize algo if missing
      if (!userData.containsKey('algo') || 
          userData['algo'] == null ||
          (userData['algo'] is Map && (userData['algo'] as Map).isEmpty)) {
        await initializeAlgoScoresIfMissing(uid);
        // Re-fetch after initialization
        final updatedSnapshot = await userDoc.get();
        final updatedData = updatedSnapshot.data();
        if (updatedData == null) return;
        userData['algo'] = updatedData['algo'];
      }

      final algo = userData['algo'];
      if (algo is! Map) return;

      final currentActivityScore = (algo['activityScore'] as num?)?.toInt() ?? 500;
      final lastActiveAt = algo['lastActiveAt'] as Timestamp?;

      // Calculate inactivity penalty
      int activityScore = currentActivityScore;
      if (lastActiveAt != null) {
        final now = DateTime.now();
        final lastActive = lastActiveAt.toDate();
        final hoursSinceActive = now.difference(lastActive).inHours;

        if (hoursSinceActive > 48) {
          // Reduce by 5 per day (24 hours)
          final daysInactive = (hoursSinceActive - 48) ~/ 24;
          final penalty = daysInactive * 5;
          activityScore = currentActivityScore - penalty;
        }
      }

      // Add +2 for current activity
      activityScore += 2;

      // Clamp to safe range
      activityScore = _clampScore(activityScore);

      // Update with transaction for safety
      await _firestore.runTransaction((transaction) async {
        final doc = await transaction.get(userDoc);
        if (!doc.exists) return;

        final data = doc.data();
        if (data == null) return;

        final existingAlgo = data['algo'];
        if (existingAlgo is! Map) return;

        transaction.update(userDoc, {
          'algo.activityScore': activityScore,
          'algo.lastActiveAt': FieldValue.serverTimestamp(),
        });
      });

      // Notify backend (fire-and-forget) with safe auth checks and delay
      if (FirebaseAuth.instance.currentUser == null) return;

      final authUid = FirebaseAuth.instance.currentUser!.uid;
      if (authUid.isEmpty) return;

      Future.delayed(const Duration(seconds: 2), () {
        _functions.httpsCallable('userActive').call({
          'uid': authUid,
        }).catchError((_) {});
      });
    } catch (e) {
      // Fail-safe: silently ignore errors
    }
  }

  /// Update desirabilityScore when user receives a like
  /// +4 desirabilityScore (max 1000)
  Future<void> onLikeReceived(String uid) async {
    if (uid.isEmpty) return;

    try {
      final userDoc = _usersCollection.doc(uid);
      
      await _firestore.runTransaction((transaction) async {
        final doc = await transaction.get(userDoc);
        if (!doc.exists) return;

        final data = doc.data();
        if (data == null) return;

        // Initialize algo if missing
        if (!data.containsKey('algo') || 
            data['algo'] == null ||
            (data['algo'] is Map && (data['algo'] as Map).isEmpty)) {
          // Can't initialize in transaction, so we'll do it after
          return;
        }

        final algo = data['algo'];
        if (algo is! Map) return;

        final currentDesirabilityScore = (algo['desirabilityScore'] as num?)?.toInt() ?? 500;
        final newScore = _clampScore(currentDesirabilityScore + 4);

        transaction.update(userDoc, {
          'algo.desirabilityScore': newScore,
        });
      });

      // Notify backend (fire-and-forget)
      if (uid.isNotEmpty) {
        _functions.httpsCallable('likeReceived').call({
          'targetUid': uid,
        }).then((_) {}, onError: (e) {
          // Backend notification failed - ignore silently
        });
      }
    } catch (e) {
      // If transaction fails due to missing algo, initialize and retry
      try {
        await initializeAlgoScoresIfMissing(uid);
        // Retry the update
        final userDoc = _usersCollection.doc(uid);
        await _firestore.runTransaction((transaction) async {
          final doc = await transaction.get(userDoc);
          if (!doc.exists) return;

          final data = doc.data();
          if (data == null) return;

          final algo = data['algo'];
          if (algo is! Map) return;

          final currentDesirabilityScore = (algo['desirabilityScore'] as num?)?.toInt() ?? 500;
          final newScore = _clampScore(currentDesirabilityScore + 4);

          transaction.update(userDoc, {
            'algo.desirabilityScore': newScore,
          });
        });
      } catch (e2) {
        // Fail-safe: silently ignore errors
      }
    }
  }

  /// Update desirabilityScore when match happens
  /// +10 desirabilityScore for both users (max 1000)
  Future<void> onMatchCreated(String uid1, String uid2) async {
    if (uid1.isEmpty || uid2.isEmpty || uid1 == uid2) return;

    try {
      final userDoc1 = _usersCollection.doc(uid1);
      final userDoc2 = _usersCollection.doc(uid2);

      // Use batch write for atomic updates
      final batch = _firestore.batch();

      // Get both user documents
      final doc1 = await userDoc1.get();
      final doc2 = await userDoc2.get();

      if (!doc1.exists || !doc2.exists) return;

      final data1 = doc1.data();
      final data2 = doc2.data();

      if (data1 == null || data2 == null) return;

      // Initialize algo if missing for both users
      bool needsInit1 = !data1.containsKey('algo') || 
                       data1['algo'] == null ||
                       (data1['algo'] is Map && (data1['algo'] as Map).isEmpty);
      bool needsInit2 = !data2.containsKey('algo') || 
                       data2['algo'] == null ||
                       (data2['algo'] is Map && (data2['algo'] as Map).isEmpty);

      if (needsInit1) {
        await initializeAlgoScoresIfMissing(uid1);
        final updatedDoc1 = await userDoc1.get();
        final updatedData1 = updatedDoc1.data();
        if (updatedData1 != null) {
          data1['algo'] = updatedData1['algo'];
        }
      }

      if (needsInit2) {
        await initializeAlgoScoresIfMissing(uid2);
        final updatedDoc2 = await userDoc2.get();
        final updatedData2 = updatedDoc2.data();
        if (updatedData2 != null) {
          data2['algo'] = updatedData2['algo'];
        }
      }

      // Calculate new scores
      final algo1 = data1['algo'];
      final algo2 = data2['algo'];

      if (algo1 is Map && algo2 is Map) {
        final currentScore1 = (algo1['desirabilityScore'] as num?)?.toInt() ?? 500;
        final currentScore2 = (algo2['desirabilityScore'] as num?)?.toInt() ?? 500;

        final newScore1 = _clampScore(currentScore1 + 10);
        final newScore2 = _clampScore(currentScore2 + 10);

        batch.update(userDoc1, {
          'algo.desirabilityScore': newScore1,
        });

        batch.update(userDoc2, {
          'algo.desirabilityScore': newScore2,
        });

        await batch.commit();
      }

      // Notify backend (fire-and-forget)
      if (uid1.isNotEmpty && uid2.isNotEmpty) {
        _functions.httpsCallable('matchCreated').call({
          'uid1': uid1,
          'uid2': uid2,
        }).then((_) {}, onError: (e) {
          // Backend notification failed - ignore silently
        });
      }
    } catch (e) {
      // Fail-safe: silently ignore errors
    }
  }

  /// Test backend connection to Firebase Cloud Functions
  /// Safe test method to verify backend connectivity
  Future<void> testBackendConnection() async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null || currentUser.uid.isEmpty) {
        print("AMOR BACKEND ERROR: No authenticated user");
        return;
      }
      final callable = _functions.httpsCallable('userActive');
      await callable.call({
        'uid': currentUser.uid,
      });
      print("AMOR BACKEND: Connected successfully");
    } catch (e) {
      print("AMOR BACKEND ERROR: $e");
    }
  }
}

