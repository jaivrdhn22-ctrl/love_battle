import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth_service.dart';
import 'match_service.dart';

/// Service for managing likes in Firestore
class LikeService {
  static final LikeService _instance = LikeService._internal();
  factory LikeService() => _instance;
  LikeService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();

  /// Collection reference for likes
  CollectionReference<Map<String, dynamic>> get _likesCollection =>
      _firestore.collection('likes');

  /// Handle like action - saves like and checks for match
  Future<void> handleLike(String targetUid) async {
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) {
      throw Exception('No authenticated user');
    }

    if (currentUid == targetUid) {
      throw Exception('Cannot like yourself');
    }

    final docId = '${currentUid}_${targetUid}';

    try {
      final existingLike = await _likesCollection.doc(docId).get();
      if (existingLike.exists) {
        return;
      }

      await _likesCollection.doc(docId).set({
        'fromUid': currentUid,
        'toUid': targetUid,
        'createdAt': FieldValue.serverTimestamp(),
      });

      final reverseDocId = '${targetUid}_${currentUid}';
      final reverseLike = await _likesCollection.doc(reverseDocId).get();
      
      if (reverseLike.exists) {
        final matchService = MatchService();
        await matchService.createMatch(currentUid, targetUid);
      }
    } catch (e) {
      throw Exception('Failed to handle like: ${e.toString()}');
    }
  }

  /// Check if current user has liked a target user
  Future<bool> hasLiked(String targetUid) async {
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) return false;

    final docId = '${currentUid}_${targetUid}';
    final doc = await _likesCollection.doc(docId).get();
    return doc.exists;
  }

  /// Get all users that current user has liked
  Stream<List<String>> getLikedUserIds() {
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) {
      return Stream.value([]);
    }

    return _likesCollection
        .where('fromUid', isEqualTo: currentUid)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => doc.data()['toUid'])
              .whereType<String>()   // <-- FIX HERE
              .toList(),
        );
  }

  /// Get all users that have liked current user
  Stream<List<String>> getLikedByUserIds() {
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) {
      return Stream.value([]);
    }

    return _likesCollection
        .where('toUid', isEqualTo: currentUid)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => doc.data()['fromUid'])
              .whereType<String>()   // <-- FIX HERE
              .toList(),
        );
  }
}

