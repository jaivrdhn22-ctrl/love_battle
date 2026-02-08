import 'package:cloud_firestore/cloud_firestore.dart';
import 'algorithm_score_service.dart';

/// Service for managing behavioral scoring layer in AMOR algorithm
/// 
/// Handles:
/// - Tracking swipe behavior (swipeCount, rightSwipeCount)
/// - Anti-desperate logic (selectivity evaluation)
/// - Ghosting detection and penalties
/// 
/// CRITICAL: This service ONLY updates scoring.
/// It does NOT affect UI directly.
class AlgorithmBehaviorService {
  static final AlgorithmBehaviorService _instance = AlgorithmBehaviorService._internal();
  factory AlgorithmBehaviorService() => _instance;
  AlgorithmBehaviorService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Collection reference for users
  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      _firestore.collection('users');

  /// Clamp visibilityScore to safe range (100-1000)
  int _clampVisibilityScore(int score) {
    if (score > 1000) return 1000;
    if (score < 100) return 100;
    return score;
  }

  /// Clamp desirabilityScore to safe range (100-1000)
  int _clampDesirabilityScore(int score) {
    if (score > 1000) return 1000;
    if (score < 100) return 100;
    return score;
  }

  /// Clamp responseScore to safe range (min 100)
  int _clampResponseScore(int score) {
    if (score < 100) return 100;
    return score;
  }

  /// Initialize algo if missing (safe initialization)
  Future<void> _ensureAlgoExists(String uid) async {
    try {
      final userDoc = _usersCollection.doc(uid);
      final userSnapshot = await userDoc.get();
      
      if (!userSnapshot.exists) return;

      final userData = userSnapshot.data();
      if (userData == null) return;

      // Check if algo field exists and is valid
      if (userData.containsKey('algo')) {
        final algo = userData['algo'];
        if (algo is Map && algo.isNotEmpty) {
          // Algo already exists - ensure required fields exist
          final algoMap = algo as Map<String, dynamic>;
          if (!algoMap.containsKey('swipeCount')) {
            await userDoc.set({
              'algo.swipeCount': 0,
              'algo.rightSwipeCount': algoMap['rightSwipeCount'] ?? 0,
            }, SetOptions(merge: true));
          }
          if (!algoMap.containsKey('rightSwipeCount')) {
            await userDoc.set({
              'algo.rightSwipeCount': 0,
            }, SetOptions(merge: true));
          }
          return;
        }
      }

      // Initialize algo if missing
      final algoService = AlgorithmScoreService();
      await algoService.initializeAlgoScoresIfMissing(uid);
    } catch (e) {
      // Fail-safe: silently ignore errors
    }
  }

  /// Record swipe behavior
  /// 
  /// Increments algo.swipeCount
  /// If right swipe, increments algo.rightSwipeCount
  /// Uses safe transaction update
  /// Creates algo if missing
  /// 
  /// Parameters:
  /// - [uid]: User ID who performed the swipe
  /// - [isRightSwipe]: true for like, false for pass
  Future<void> recordSwipe({
    required String uid,
    required bool isRightSwipe,
  }) async {
    if (uid.isEmpty) return;

    try {
      // Ensure algo exists before transaction
      await _ensureAlgoExists(uid);

      final userDoc = _usersCollection.doc(uid);

      // Use transaction for safe update
      await _firestore.runTransaction((transaction) async {
        final doc = await transaction.get(userDoc);
        if (!doc.exists) return;

        final data = doc.data();
        if (data == null) return;

        final algo = data['algo'];
        if (algo is! Map) {
          // Algo missing - initialize after transaction
          return;
        }

        final currentSwipeCount = (algo['swipeCount'] as num?)?.toInt() ?? 0;
        final currentRightSwipeCount = (algo['rightSwipeCount'] as num?)?.toInt() ?? 0;

        // Increment swipeCount
        final newSwipeCount = currentSwipeCount + 1;
        
        // Increment rightSwipeCount if right swipe
        final newRightSwipeCount = isRightSwipe 
            ? currentRightSwipeCount + 1 
            : currentRightSwipeCount;

        transaction.update(userDoc, {
          'algo.swipeCount': newSwipeCount,
          'algo.rightSwipeCount': newRightSwipeCount,
        });
      });
    } catch (e) {
      // Fail-safe: if transaction fails due to missing algo, initialize and retry once
      try {
        await _ensureAlgoExists(uid);
        final userDoc = _usersCollection.doc(uid);
        
        await _firestore.runTransaction((transaction) async {
          final doc = await transaction.get(userDoc);
          if (!doc.exists) return;

          final data = doc.data();
          if (data == null) return;

          final algo = data['algo'];
          if (algo is! Map) return;

          final currentSwipeCount = (algo['swipeCount'] as num?)?.toInt() ?? 0;
          final currentRightSwipeCount = (algo['rightSwipeCount'] as num?)?.toInt() ?? 0;

          final newSwipeCount = currentSwipeCount + 1;
          final newRightSwipeCount = isRightSwipe 
              ? currentRightSwipeCount + 1 
              : currentRightSwipeCount;

          transaction.update(userDoc, {
            'algo.swipeCount': newSwipeCount,
            'algo.rightSwipeCount': newRightSwipeCount,
          });
        });
      } catch (e2) {
        // Fail-safe: silently ignore errors to prevent crashes
      }
    }
  }

  /// Evaluate selectivity and apply anti-desperate logic
  /// 
  /// Rules:
  /// - If swipeCount >= 25:
  ///   - Calculate ratio = rightSwipeCount / swipeCount
  ///   - If ratio > 0.8 (too desperate): visibilityScore -= 120, desirabilityScore -= 80
  ///   - If ratio < 0.35 (very selective): desirabilityScore += 40
  /// 
  /// Clamps:
  /// - visibilityScore: min 100, max 1000
  /// - desirabilityScore: min 100, max 1000
  /// 
  /// Parameters:
  /// - [uid]: User ID to evaluate
  Future<void> evaluateSelectivity(String uid) async {
    if (uid.isEmpty) return;

    try {
      final userDoc = _usersCollection.doc(uid);
      
      await _firestore.runTransaction((transaction) async {
        final doc = await transaction.get(userDoc);
        if (!doc.exists) return;

        final data = doc.data();
        if (data == null) return;

        final algo = data['algo'];
        if (algo is! Map) return;

        final swipeCount = (algo['swipeCount'] as num?)?.toInt() ?? 0;
        final rightSwipeCount = (algo['rightSwipeCount'] as num?)?.toInt() ?? 0;

        // Only evaluate if swipeCount >= 25
        if (swipeCount < 25) return;

        // Calculate ratio
        final ratio = swipeCount > 0 ? rightSwipeCount / swipeCount : 0.0;

        // Get current scores
        final currentVisibilityScore = (algo['visibilityScore'] as num?)?.toInt() ?? 500;
        final currentDesirabilityScore = (algo['desirabilityScore'] as num?)?.toInt() ?? 500;

        int newVisibilityScore = currentVisibilityScore;
        int newDesirabilityScore = currentDesirabilityScore;

        // Apply anti-desperate logic
        if (ratio > 0.8) {
          // Too desperate: reduce scores
          newVisibilityScore = currentVisibilityScore - 120;
          newDesirabilityScore = currentDesirabilityScore - 80;
        } else if (ratio < 0.35) {
          // Very selective: reward
          newDesirabilityScore = currentDesirabilityScore + 40;
        }

        // Clamp scores
        newVisibilityScore = _clampVisibilityScore(newVisibilityScore);
        newDesirabilityScore = _clampDesirabilityScore(newDesirabilityScore);

        // Update scores
        transaction.update(userDoc, {
          'algo.visibilityScore': newVisibilityScore,
          'algo.desirabilityScore': newDesirabilityScore,
        });
      });
    } catch (e) {
      // Fail-safe: silently ignore errors to prevent crashes
    }
  }

  /// Apply ghost penalty for users who don't message after match
  /// 
  /// If 48h passed AND no message:
  /// - responseScore -= 60
  /// 
  /// Clamp:
  /// - responseScore: min 100
  /// 
  /// DO NOT block chat - only scoring penalty
  /// 
  /// Parameters:
  /// - [uid]: User ID to check
  /// - [matchCreatedAt]: When the match was created
  /// - [messageSent]: Whether user has sent a message
  Future<void> applyGhostPenalty({
    required String uid,
    required DateTime matchCreatedAt,
    required bool messageSent,
  }) async {
    if (uid.isEmpty) return;

    // If message was sent, no penalty
    if (messageSent) return;

    try {
      final now = DateTime.now();
      final hoursSinceMatch = now.difference(matchCreatedAt).inHours;

      // Only apply penalty if 48h passed
      if (hoursSinceMatch < 48) return;

      final userDoc = _usersCollection.doc(uid);

      await _firestore.runTransaction((transaction) async {
        final doc = await transaction.get(userDoc);
        if (!doc.exists) return;

        final data = doc.data();
        if (data == null) return;

        final algo = data['algo'];
        if (algo is! Map) return;

        final currentResponseScore = (algo['responseScore'] as num?)?.toInt() ?? 500;
        final newResponseScore = _clampResponseScore(currentResponseScore - 60);

        transaction.update(userDoc, {
          'algo.responseScore': newResponseScore,
        });
      });
    } catch (e) {
      // Fail-safe: silently ignore errors to prevent crashes
    }
  }
}

