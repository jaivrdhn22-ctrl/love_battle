import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth_service.dart';

/// Service for managing matches in Firestore
class MatchService {
  static final MatchService _instance = MatchService._internal();
  factory MatchService() => _instance;
  MatchService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();

  /// Collection reference for matches
  CollectionReference<Map<String, dynamic>> get _matchesCollection =>
      _firestore.collection('matches');

  /// Create a match between two users
  /// matchId = combined uid (sorted alphabetically)
  Future<void> createMatch(String uid1, String uid2) async {
    if (uid1 == uid2) {
      throw Exception('Cannot match user with themselves');
    }

    // Create sorted match ID
    final sortedUids = [uid1, uid2]..sort();
    final matchId = '${sortedUids[0]}_${sortedUids[1]}';

    try {
      // Check if match already exists
      final existingMatch = await _matchesCollection.doc(matchId).get();
      if (existingMatch.exists) {
        return; // Match already exists
      }

      // Create match document
      await _matchesCollection.doc(matchId).set({
        'matchId': matchId,
        'users': sortedUids,
        'createdAt': FieldValue.serverTimestamp(),
        'isActive': true,
      });

      // Optionally delete like entries (as mentioned in requirements)
      // This is optional, so we'll keep likes for reference
    } catch (e) {
      throw Exception('Failed to create match: ${e.toString()}');
    }
  }

  /// Check if two users are matched
  Future<bool> areMatched(String uid1, String uid2) async {
    final sortedUids = [uid1, uid2]..sort();
    final matchId = '${sortedUids[0]}_${sortedUids[1]}';

    final matchDoc = await _matchesCollection.doc(matchId).get();
    if (!matchDoc.exists) return false;

    final data = matchDoc.data();
    return data?['isActive'] == true;
  }

  /// Get all matches for current user
  Stream<List<String>> getMatchedUserIds() {
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) {
      return Stream.value([]);
    }

    return _matchesCollection
        .where('users', arrayContains: currentUid)
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      final matchedUids = <String>{};
      for (var doc in snapshot.docs) {
        final data = doc.data();
        final users = (data['users'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            [];
        for (var uid in users) {
          if (uid != currentUid) {
            matchedUids.add(uid);
          }
        }
      }
      return matchedUids.toList();
    });
  }

  /// Get match document ID for two users
  String getMatchId(String uid1, String uid2) {
    final sortedUids = [uid1, uid2]..sort();
    return '${sortedUids[0]}_${sortedUids[1]}';
  }
}

