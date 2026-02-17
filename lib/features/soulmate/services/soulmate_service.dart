import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Service for calculating soulmate compatibility between users
/// Implements psychology rules to ensure positive user experience
class SoulmateService {
  static final SoulmateService _instance = SoulmateService._internal();
  factory SoulmateService() => _instance;
  SoulmateService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Collection reference for users
  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      _firestore.collection('users');

  /// Collection reference for locked soulmate scores
  CollectionReference<Map<String, dynamic>> get _soulmateScoresCollection =>
      _firestore.collection('soulmateScores');

  /// Default compatibility score when data is missing
  /// Set to 72% to provide a positive medium match experience
  static const int _defaultCompatibilityScore = 72;

  /// Minimum compatibility score to show (psychology rule)
  static const int _minCompatibilityScore = 40;

  /// Maximum random score when below minimum (psychology rule)
  static const int _maxRandomScore = 55;

  /// Calculate compatibility percentage between two users
  /// 
  /// Returns an integer between 40-100 representing compatibility percentage.
  /// 
  /// Psychology Rules Applied:
  /// - If calculated score < 40%, returns random value between 40-55%
  /// - If one or both users haven't completed quiz, returns default 72%
  /// 
  /// Parameters:
  /// - [userA]: UID of first user
  /// - [userB]: UID of second user
  /// 
  /// Returns:
  /// - Integer compatibility score (40-100)
  /// 
  /// Throws:
  /// - Exception if Firestore read fails
  static Future<int> getCompatibility(String userA, String userB) async {
    return _instance._getCompatibilityInternal(userA, userB);
  }

  /// Internal implementation of compatibility calculation
  /// 
  /// DESTINY LOCK SYSTEM:
  /// - First checks Firestore for locked score
  /// - If exists, returns saved score immediately (destiny locked)
  /// - If not, calculates, saves, and returns (destiny created)
  Future<int> _getCompatibilityInternal(String userA, String userB) async {
    try {
      // ===============================
      // STEP 1: CHECK FOR LOCKED SCORE
      // ===============================
      final pairId = _createPairId(userA, userB);
      final scoreDoc = await _soulmateScoresCollection.doc(pairId).get();
      
      if (scoreDoc.exists) {
        // Score is locked - return saved destiny score
        final data = scoreDoc.data();
        final savedScore = data?['score'];
        
        if (savedScore is int) {
          // Ensure score is in valid range
          if (savedScore >= 45 && savedScore <= 98) {
            return savedScore;
          }
        }
        // If saved score is invalid, fall through to recalculate
      }

      // ===============================
      // STEP 2: CALCULATE NEW SCORE
      // ===============================
      // Fetch soulmate data for both users in parallel
      final userADoc = _usersCollection.doc(userA).get();
      final userBDoc = _usersCollection.doc(userB).get();
      
      final results = await Future.wait([userADoc, userBDoc]);
      final userAData = results[0].data();
      final userBData = results[1].data();

      // Safely extract answers for both users
      final answersA = _getAnswersMap(userAData);
      final answersB = _getAnswersMap(userBData);

      // Handle missing data gracefully
      if (answersA.isEmpty && answersB.isEmpty) {
        // Both users haven't completed quiz - return default
        return _defaultCompatibilityScore;
      }

      if (answersA.isEmpty || answersB.isEmpty) {
        // One user hasn't completed quiz - return default
        return _defaultCompatibilityScore;
      }

      // Calculate compatibility based on multiple factors
      int compatibilityScore;
      try {
        compatibilityScore = _calculateCompatibility(
          answersA, 
          answersB, 
          userAData, 
          userBData
        );
        
        // HARD RANGE CLAMP: Never below 45, never above 98
        if (compatibilityScore < 45) {
          compatibilityScore = 45;
        } else if (compatibilityScore > 98) {
          compatibilityScore = 98;
        }
      } catch (e) {
        // Zero crash guarantee: fallback to default on any error
        return _defaultCompatibilityScore;
      }

      // Apply psychology rule: never show below 40%
      final finalScore = _applyPsychologyRule(compatibilityScore);
      
      // Final hard clamp to ensure 45-98 range (override psychology rule if needed)
      int lockedScore = finalScore;
      if (lockedScore < 45) lockedScore = 45;
      if (lockedScore > 98) lockedScore = 98;

      // ===============================
      // STEP 3: LOCK SCORE IN FIRESTORE
      // ===============================
      try {
        await _soulmateScoresCollection.doc(pairId).set({
          'users': [userA, userB],
          'score': lockedScore,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        // Fail-safe: if save fails, still return the score
        // Score will be recalculated next time, but user gets result now
      }

      return lockedScore;
    } catch (e) {
      // On any error, return default to prevent crashes
      return _defaultCompatibilityScore;
    }
  }

  /// Create sorted pair ID for Firestore document
  /// Format: smallerUid_biggerUid
  /// Ensures consistent document ID regardless of parameter order
  String _createPairId(String userA, String userB) {
    final sortedUids = [userA, userB]..sort();
    return '${sortedUids[0]}_${sortedUids[1]}';
  }

  /// Apply psychology rule to compatibility score
  /// 
  /// Ensures we never show discouraging low percentages (< 40%).
  /// If score is below 40%, returns a random value between 40-55%
  /// to maintain user interest and engagement.
  /// 
  /// Parameters:
  /// - [score]: Raw calculated compatibility score
  /// 
  /// Returns:
  /// - Adjusted score (minimum 40%)
  static int applyPsychologyRule(int score) {
    if (score < _minCompatibilityScore) {
      // Generate random score between 40-55 to keep it positive but not too high
      final random = Random();
      return _minCompatibilityScore + 
             random.nextInt(_maxRandomScore - _minCompatibilityScore + 1);
    }
    return score;
  }

  /// Instance method version of applyPsychologyRule (for internal use)
  int _applyPsychologyRule(int score) {
    return applyPsychologyRule(score);
  }

  /// Safely extract answers map from user Firestore data
  /// 
  /// Handles various data structures and missing fields gracefully.
  /// Returns empty map if data is missing or invalid.
  /// 
  /// Parameters:
  /// - [userData]: Firestore document data for a user
  /// 
  /// Returns:
  /// - Map of question IDs to answers (q1: 0, q2: 1, etc.)
  /// - Empty map if data is missing or invalid
  Map<String, int> _getAnswersMap(Map<String, dynamic>? userData) {
    if (userData == null) return {};

    // Navigate to soulmateData.answers
    final soulmateData = userData['soulmateData'];
    if (soulmateData == null || soulmateData is! Map) return {};

    final answers = soulmateData['answers'];
    if (answers == null || answers is! Map) return {};

    // Convert to Map<String, int>, filtering out invalid entries
    final result = <String, int>{};
    answers.forEach((key, value) {
      if (key is String && value is int) {
        result[key] = value;
      }
    });

    return result;
  }

  /// 💎 FINAL AMOR COMPATIBILITY ENGINE
  /// Calculates compatibility percentage using multiple weighted factors:
  /// - Quiz answers match (30%)
  /// - Shared interests (20%)
  /// - College similarity (10%)
  /// - Desirability balance (15%)
  /// - Activity match (10%)
  /// - Destiny randomness (15%)
  /// 
  /// Returns a normalized score between 45-98
  int _calculateCompatibility(
    Map<String, int> answersA,
    Map<String, int> answersB,
    Map<String, dynamic>? userAData,
    Map<String, dynamic>? userBData,
  ) {
    final random = Random();

    /// ---------------- QUIZ MATCH (30%) ----------------
    int quizScore = 0;
    final commonQuestions = answersA.keys
        .where((q) => answersB.containsKey(q))
        .toList();

    if (commonQuestions.isNotEmpty) {
      int match = 0;
      for (var q in commonQuestions) {
        if (answersA[q] == answersB[q]) match++;
      }
      final percent = match / commonQuestions.length;
      quizScore = (percent * 30).round();
    }

    /// ---------------- INTEREST MATCH (20%) ----------------
    int interestScore = 0;
    try {
      final List aInterests =
          (userAData?['interests'] as List?) ?? [];
      final List bInterests =
          (userBData?['interests'] as List?) ?? [];

      if (aInterests.isNotEmpty && bInterests.isNotEmpty) {
        final common = aInterests
            .where((i) => bInterests.contains(i))
            .length;

        final maxLen =
            max(aInterests.length, bInterests.length);

        interestScore =
            ((common / maxLen) * 20).round();
      }
    } catch (_) {}

    /// ---------------- COLLEGE SIMILARITY (10%) ----------------
    int collegeScore = 0;
    if (userAData != null && userBData != null) {
      if (userAData['campus'] == userBData['campus']) {
        collegeScore += 4;
      }
      if (userAData['course'] == userBData['course']) {
        collegeScore += 3;
      }
      if (userAData['year'] == userBData['year']) {
        collegeScore += 3;
      }
    }

    /// ---------------- DESIRABILITY BALANCE (15%) ----------------
    int desirabilityScore = 0;
    try {
      final aDes =
          userAData?['algo']?['desirabilityScore'] ?? 500;
      final bDes =
          userBData?['algo']?['desirabilityScore'] ?? 500;

      final diff = (aDes - bDes).abs();

      if (diff < 80) {
        desirabilityScore = 15;
      } else if (diff < 200) {
        desirabilityScore = 10;
      } else {
        desirabilityScore = 6;
      }
    } catch (_) {}

    /// ---------------- ACTIVITY MATCH (10%) ----------------
    int activityScore = 0;
    try {
      final aAct =
          userAData?['algo']?['activityScore'] ?? 500;
      final bAct =
          userBData?['algo']?['activityScore'] ?? 500;

      final diff = (aAct - bAct).abs();

      if (diff < 120) {
        activityScore = 10;
      } else if (diff < 300) {
        activityScore = 6;
      } else {
        activityScore = 3;
      }
    } catch (_) {}

    /// ---------------- DESTINY RANDOMNESS (15%) ----------------
    final destinyScore = random.nextInt(16); // 0–15

    /// ---------------- TOTAL RAW SCORE ----------------
    final rawScore = quizScore +
        interestScore +
        collegeScore +
        desirabilityScore +
        activityScore +
        destinyScore;

    /// Normalize raw (0–100) → (45–98)
    double finalScore = 45 + (rawScore * 0.53);

    /// dynamic ±3 variation
    finalScore += (random.nextDouble() * 6) - 3;

    if (finalScore > 98) finalScore = 98;
    if (finalScore < 45) finalScore = 45;

    return finalScore.round();
  }

  /// Check if soulmate popup has already been shown for this pair
  /// 
  /// Parameters:
  /// - [userA]: UID of first user
  /// - [userB]: UID of second user
  /// 
  /// Returns:
  /// - true if popup was already shown, false otherwise
  /// - Returns false on any error (fail-safe: allow showing)
  static Future<bool> hasSoulmatePopupBeenShown(String userA, String userB) async {
    return _instance._hasSoulmatePopupBeenShownInternal(userA, userB);
  }

  /// Internal implementation of soulmate popup history check
  Future<bool> _hasSoulmatePopupBeenShownInternal(String userA, String userB) async {
    try {
      // Create sorted pair ID (same format as match ID)
      final sortedUids = [userA, userB]..sort();
      final pairId = '${sortedUids[0]}_${sortedUids[1]}';

      // Check current user's soulmate history
      final currentUid = userA; // Assuming userA is current user
      final userDoc = _usersCollection.doc(currentUid);
      final userData = await userDoc.get();

      if (!userData.exists) {
        return false; // No history, allow showing
      }

      final data = userData.data();
      final soulmateHistory = data?['soulmateHistory'];
      
      if (soulmateHistory == null) {
        return false; // No history, allow showing
      }

      // Handle both List and Map formats
      if (soulmateHistory is List) {
        return soulmateHistory.contains(pairId);
      } else if (soulmateHistory is Map) {
        return soulmateHistory.containsKey(pairId);
      }

      return false; // Invalid format, allow showing
    } catch (e) {
      // Fail-safe: on error, allow showing (don't block user experience)
      return false;
    }
  }

  /// Mark soulmate popup as shown for this pair
  /// 
  /// Parameters:
  /// - [userA]: UID of first user (current user)
  /// - [userB]: UID of second user (matched user)
  /// 
  /// This persists the history to prevent showing popup again for same pair
  static Future<void> markSoulmatePopupAsShown(String userA, String userB) async {
    await _instance._markSoulmatePopupAsShownInternal(userA, userB);
  }

  /// Internal implementation of marking soulmate popup as shown
  Future<void> _markSoulmatePopupAsShownInternal(String userA, String userB) async {
    try {
      // Create sorted pair ID (same format as match ID)
      final sortedUids = [userA, userB]..sort();
      final pairId = '${sortedUids[0]}_${sortedUids[1]}';

      // Update current user's soulmate history
      final currentUid = userA; // Assuming userA is current user
      final userDoc = _usersCollection.doc(currentUid);
      
      // Get existing history
      final userData = await userDoc.get();
      final existingData = userData.data();
      final existingHistory = existingData?['soulmateHistory'];

      // Build new history list
      final List<String> historyList;
      if (existingHistory is List) {
        historyList = existingHistory.map((e) => e.toString()).toList();
      } else {
        historyList = [];
      }

      // Add new pair ID if not already present
      if (!historyList.contains(pairId)) {
        historyList.add(pairId);
      }

      // Update Firestore with new history
      await userDoc.set({
        'soulmateHistory': historyList,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      // Fail-safe: silently ignore errors to prevent crashes
      // History will reset, but that's acceptable
    }
  }
}