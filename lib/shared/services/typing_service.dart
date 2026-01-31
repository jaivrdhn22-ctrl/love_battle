import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';

class TypingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Per-chat debounce (IMPORTANT)
  final Map<String, Timer> _debounceTimers = {};

  /// Public API — safe to call frequently
  void setTyping({
    required String chatId,
    required String userId,
    required bool isTyping,
  }) {
    // Cancel previous debounce for this chat
    _debounceTimers[chatId]?.cancel();

    _debounceTimers[chatId] = Timer(
      const Duration(milliseconds: 300),
      () async {
        await _firestore.collection('typing').doc(chatId).set(
          {
            userId: {
              'isTyping': isTyping,
              'at': FieldValue.serverTimestamp(),
            },
          },
          SetOptions(merge: true),
        );
      },
    );
  }

  /// Stream typing state of the OTHER user
  Stream<bool> isOtherUserTyping({
    required String chatId,
    required String otherUserId,
  }) {
    return _firestore
        .collection('typing')
        .doc(chatId)
        .snapshots()
        .map((doc) {
      if (!doc.exists) return false;

      final data = doc.data();
      if (data == null) return false;

      final entry = data[otherUserId];
      if (entry == null) return false;

      final bool isTyping = entry['isTyping'] == true;
      final Timestamp? at = entry['at'] as Timestamp?;

      if (!isTyping || at == null) return false;

      // 🔒 Hard safety cutoff (prevents ghost typing)
      final secondsAgo =
          DateTime.now().difference(at.toDate()).inSeconds;

      return secondsAgo <= 4;
    });
  }

  /// Call when leaving chat (optional but clean)
  Future<void> stopTyping({
    required String chatId,
    required String userId,
  }) async {
    await _firestore.collection('typing').doc(chatId).set(
      {
        userId: {
          'isTyping': false,
          'at': FieldValue.serverTimestamp(),
        },
      },
      SetOptions(merge: true),
    );
  }
}
