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
  Future<int> _getCompatibilityInternal(String userA, String userB) async {
    try {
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

      // Calculate compatibility based on matching answers
      final compatibilityScore = _calculateCompatibility(answersA, answersB);

      // Apply psychology rule: never show below 40%
      return _applyPsychologyRule(compatibilityScore);
    } catch (e) {
      // On any error, return default to prevent crashes
      return _defaultCompatibilityScore;
    }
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

  /// Calculate compatibility percentage from two answer maps
  /// 
  /// Compares answers for questions that both users have answered.
  /// Returns percentage of matching answers.
  /// 
  /// Formula: (sameAnswers / totalQuestionsAnsweredByBoth) * 100
  /// 
  /// Parameters:
  /// - [answersA]: Answers map for user A
  /// - [answersB]: Answers map for user B
  /// 
  /// Returns:
  /// - Compatibility percentage (0-100)
  int _calculateCompatibility(
    Map<String, int> answersA,
    Map<String, int> answersB,
  ) {
    if (answersA.isEmpty || answersB.isEmpty) {
      return 0;
    }

    // Find questions answered by both users
    final commonQuestions = answersA.keys
        .where((questionId) => answersB.containsKey(questionId))
        .toList();

    if (commonQuestions.isEmpty) {
      // No common questions - return 0 (will be adjusted by psychology rule)
      return 0;
    }

    // Count matching answers
    int matchingAnswers = 0;
    for (final questionId in commonQuestions) {
      if (answersA[questionId] == answersB[questionId]) {
        matchingAnswers++;
      }
    }

    // Calculate percentage: (matching / total) * 100
    final percentage = (matchingAnswers / commonQuestions.length) * 100;
    
    // Round to nearest integer
    return percentage.round();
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

