import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_service.dart';
import '../../features/boost/services/boost_service.dart';
import 'match_service.dart';
import 'chat_service.dart';
import 'algorithm_score_service.dart';
import 'algorithm_behavior_service.dart';
import 'feed_memory_service.dart';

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
  /// Safe: handles errors gracefully, prevents crashes, retries on failure
  /// Enhanced with retry logic and guaranteed chat creation
  Future<void> handleLike(String targetUid) async {
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null || currentUid.isEmpty) {
      return; // Silently fail if no user
    }

    if (currentUid == targetUid || targetUid.isEmpty) {
      return; // Silently ignore invalid inputs
    }

    final docId = '${currentUid}_${targetUid}';

    // Retry logic: attempt up to 3 times with exponential backoff
    int attempts = 0;
    const maxAttempts = 3;
    bool likeSaved = false;
    
    while (attempts < maxAttempts && !likeSaved) {
      try {
        // Check if like already exists
        final existingLike = await _likesCollection.doc(docId).get();
        if (existingLike.exists) {
          likeSaved = true; // Like already exists, continue to check for match
          break;
        }
        await _likesCollection.doc(docId).set({
          'fromUid': currentUid,
          'toUid': targetUid,
          'createdAt': FieldValue.serverTimestamp(),
        });

        BoostService.instance.trackBoostLike(targetUid).catchError((_) {});

        // Update desirabilityScore for target user (who received the like)
        final algoService = AlgorithmScoreService();
        algoService.onLikeReceived(targetUid).catchError((_) {
          // Fail-safe: silently ignore errors
        });
        
        // Track swipe behavior for current user (who performed the like)
        final behaviorService = AlgorithmBehaviorService();
        behaviorService.recordSwipe(
          uid: currentUid,
          isRightSwipe: true,
        ).catchError((_) {
          // Fail-safe: silently ignore errors
        });
        
        // Evaluate selectivity after recording swipe
        behaviorService.evaluateSelectivity(currentUid).catchError((_) {
          // Fail-safe: silently ignore errors
        });

        likeSaved = true; // Success
      } catch (e) {
        attempts++;
        if (attempts >= maxAttempts) {
          // Final attempt failed - silently fail to prevent crashes
          return;
        }
        // Exponential backoff: wait 100ms, 200ms, 400ms
        await Future.delayed(Duration(milliseconds: 100 * (1 << (attempts - 1))));
      }
    }

    // Only proceed to check for match if like was saved successfully
    if (!likeSaved) {
      return;
    }

    FeedMemoryService.instance.recordLike(targetUid).catchError((_) {});

    // Check for mutual like (match) - with retry
    try {
      final reverseDocId = '${targetUid}_${currentUid}';
      final reverseLike = await _likesCollection.doc(reverseDocId).get();
      
      if (reverseLike.exists) {
        // Create match (safe: handles duplicates internally, has its own retry logic)
        final matchService = MatchService();
        await matchService.createMatch(currentUid, targetUid);
        
        // Auto-create chat thread on match (both users can see chat immediately)
        // Guaranteed chat creation with retry
        final chatService = ChatService();
        // Retry chat creation up to 2 times
        int chatAttempts = 0;
        while (chatAttempts < 2) {
          final chatCreated = await chatService.autoCreateChatThread(targetUid);
          if (chatCreated) break;
          chatAttempts++;
          if (chatAttempts < 2) {
            await Future.delayed(Duration(milliseconds: 200));
          }
        }
      }
    } catch (e) {
      // Fail safe: silently ignore errors - match/chat creation will be retried on next like if needed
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

