import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_service.dart';
import 'chat_service.dart';
import 'algorithm_score_service.dart';
import '../../features/boost/services/boost_service.dart';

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
  /// Safe: prevents duplicates, handles errors gracefully, retries on failure
  Future<void> createMatch(String uid1, String uid2) async {
    if (uid1 == uid2 || uid1.isEmpty || uid2.isEmpty) {
      return; // Silently ignore invalid inputs
    }

    // Create sorted match ID
    final sortedUids = [uid1, uid2]..sort();
    final matchId = '${sortedUids[0]}_${sortedUids[1]}';

    // Retry logic: attempt up to 3 times with exponential backoff
    int attempts = 0;
    const maxAttempts = 3;
    
    while (attempts < maxAttempts) {
      try {
        bool isNewMatch = false;
        
        // Use transaction to prevent race conditions
        await _firestore.runTransaction((transaction) async {
          final matchRef = _matchesCollection.doc(matchId);
          final matchDoc = await transaction.get(matchRef);
          
          if (matchDoc.exists) {
            // Match already exists - ensure it's active
            final data = matchDoc.data();
            if (data?['isActive'] != true) {
              transaction.update(matchRef, {
                'isActive': true,
                'updatedAt': FieldValue.serverTimestamp(),
              });
            }
            return; // Match already exists
          }

          // Create new match document
          transaction.set(matchRef, {
            'matchId': matchId,
            'users': sortedUids,
            'createdAt': FieldValue.serverTimestamp(),
            'isActive': true,
          });
          
          isNewMatch = true;
        });
        
        // Update desirabilityScore for both users only when NEW match is created
        if (isNewMatch) {
          final algoService = AlgorithmScoreService();
          algoService.onMatchCreated(uid1, uid2).catchError((_) {
            // Fail-safe: silently ignore errors
          });
          BoostService.instance
              .trackBoostMatchPair(uid1, uid2)
              .catchError((_) {});
        }
        
        // Success - break out of retry loop
        return;
      } catch (e) {
        attempts++;
        if (attempts >= maxAttempts) {
          // Final attempt failed - silently fail to prevent crashes
          // Match creation will be retried on next like if needed
          return;
        }
        // Exponential backoff: wait 100ms, 200ms, 400ms
        await Future.delayed(Duration(milliseconds: 100 * (1 << (attempts - 1))));
      }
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

  /// Get all matches for current user with createdAt timestamp, sorted by most recent first
  /// Ensures no duplicates and always returns valid matches
  /// Enhanced with better error handling and duplicate prevention
  Stream<List<Map<String, dynamic>>> getMatchedUsersWithTimestamp() {
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) {
      return Stream.value([]);
    }

    return _matchesCollection
        .where('users', arrayContains: currentUid)
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      try {
        final matches = <String, Map<String, dynamic>>{}; // Use Map to prevent duplicates
        for (var doc in snapshot.docs) {
          try {
            final data = doc.data();
            
            // Validate match document structure
            if (data['isActive'] != true) {
              continue; // Skip inactive matches
            }
            
            final users = (data['users'] as List<dynamic>?)
                    ?.map((e) => e.toString())
                    .where((e) => e.isNotEmpty)
                    .toList() ??
                [];
            
            // Ensure users array contains exactly 2 users
            if (users.length != 2) {
              continue; // Skip invalid match documents
            }
            
            final createdAt = data['createdAt'] as Timestamp?;
            
            // Find the other user (not current user)
            String? otherUserId;
            for (var uid in users) {
              if (uid != currentUid && uid.isNotEmpty) {
                otherUserId = uid;
                break;
              }
            }
            
            // Only add if we found a valid other user and haven't seen this user before
            if (otherUserId != null && !matches.containsKey(otherUserId)) {
              matches[otherUserId] = {
                'userId': otherUserId,
                'createdAt': createdAt,
                'matchId': doc.id, // Include match ID for reference
              };
            }
          } catch (e) {
            // Fail safe: skip invalid match documents silently
            continue;
          }
        }
        
        // Convert to list and sort by createdAt descending (most recent first)
        final matchesList = matches.values.toList();
        matchesList.sort((a, b) {
          final aTime = a['createdAt'] as Timestamp?;
          final bTime = b['createdAt'] as Timestamp?;
          if (aTime == null && bTime == null) return 0;
          if (aTime == null) return 1; // null timestamps go to end
          if (bTime == null) return -1;
          return bTime.compareTo(aTime); // Descending order
        });
        
        return matchesList;
      } catch (e) {
        // Ultimate fail safe: return empty list on any error
        return <Map<String, dynamic>>[];
      }
    }).handleError((error) {
      // Handle stream errors gracefully
      return <Map<String, dynamic>>[];
    });
  }

  /// Get match document ID for two users
  String getMatchId(String uid1, String uid2) {
    final sortedUids = [uid1, uid2]..sort();
    return '${sortedUids[0]}_${sortedUids[1]}';
  }

  /// Remove a match between two users
  Future<void> removeMatch(String uid1, String uid2) async {
    final matchId = getMatchId(uid1, uid2);
    await _matchesCollection.doc(matchId).delete();
  }

  /// Check if "Say Hi" has been sent for a match
  /// Returns true if first message exists, false otherwise
  Future<bool> hasSayHiBeenSent(String otherUserId) async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null || otherUserId.isEmpty) {
        return false;
      }

      final chatService = ChatService();
      // Check if any messages exist in the chat
      final messages = await chatService.getMessages(otherUserId).first;
      return messages.isNotEmpty;
    } catch (e) {
      // Fail safe: return false on error (allow sending)
      return false;
    }
  }

  /// DEBUG: Create or update presence document for current user
  /// Temporary method for debugging purposes
  Future<void> debugUpdatePresence() async {
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) {
      return;
    }

    await _firestore
        .collection('presence')
        .doc(currentUid)
        .set({
          'isOnline': true,
          'showOnlineStatus': true,
          'lastActiveAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
  }

}

