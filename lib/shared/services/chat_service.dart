import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_service.dart';

/// Chat message model
class ChatMessage {
  ChatMessage({
    required this.id,
    required this.text,
    required this.from,
    required this.createdAt,
  });

  final String id;
  final String text;
  final String from;
  final DateTime createdAt;
}

/// Service for managing chats and messages in Firestore
class ChatService {
  static final ChatService _instance = ChatService._internal();
  factory ChatService() => _instance;
  ChatService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();

  /// Collection reference for messages
  CollectionReference<Map<String, dynamic>> get _messagesCollection =>
      _firestore.collection('messages');

  /// Send a message to a user
  Future<void> sendMessage(String otherUserId, String text) async {
    final currentUser = _authService.currentUser;
    if (currentUser == null) {
      throw Exception('No authenticated user');
    }

    final currentUid = currentUser.uid;
    if (currentUid == otherUserId) {
      throw Exception('Cannot send message to yourself');
    }

    final trimmedText = text.trim();
    if (trimmedText.isEmpty) {
      throw Exception('Message cannot be empty');
    }

    // Create chat ID (sorted alphabetically)
    final sortedUids = [currentUid, otherUserId]..sort();
    final chatId = '${sortedUids[0]}_${sortedUids[1]}';

    try {
      await _messagesCollection.add({
        'chatId': chatId,
        'from': currentUid,
        'to': otherUserId,
        'text': trimmedText,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to send message: ${e.toString()}');
    }
  }

  /// Get messages for a chat with a specific user
  Stream<List<ChatMessage>> getMessages(String otherUserId) {
    final currentUser = _authService.currentUser;
    if (currentUser == null) {
      return Stream.value([]);
    }

    final currentUid = currentUser.uid;
    final sortedUids = [currentUid, otherUserId]..sort();
    final chatId = '${sortedUids[0]}_${sortedUids[1]}';

    return _messagesCollection
        .where('chatId', isEqualTo: chatId)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        final timestamp = data['createdAt'] as Timestamp?;
        return ChatMessage(
          id: doc.id,
          text: data['text'] as String? ?? '',
          from: data['from'] as String? ?? '',
          createdAt: timestamp?.toDate() ?? DateTime.now(),
        );
      }).toList();
    });
  }

  /// Get all chats for the current user
  Stream<List<Map<String, dynamic>>> getChats() {
    final currentUser = _authService.currentUser;
    if (currentUser == null) {
      return Stream.value([]);
    }

    final currentUid = currentUser.uid;

    // Query messages where current user is sender
    final fromStream = _messagesCollection
        .where('from', isEqualTo: currentUid)
        .snapshots();

    // Query messages where current user is receiver
    final toStream = _messagesCollection
        .where('to', isEqualTo: currentUid)
        .snapshots();

    // Combine both streams using StreamController
    final controller = StreamController<List<Map<String, dynamic>>>();
    QuerySnapshot<Map<String, dynamic>>? fromSnapshot;
    QuerySnapshot<Map<String, dynamic>>? toSnapshot;

    void processSnapshots() {
      if (fromSnapshot == null || toSnapshot == null) return;

      // Combine both snapshots
      final allDocs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
      allDocs.addAll(fromSnapshot!.docs);
      allDocs.addAll(toSnapshot!.docs);

      // Group by chatId and get latest message for each chat
      final Map<String, QueryDocumentSnapshot<Map<String, dynamic>>> latestMessages = {};
      final Set<String> chatIds = {};

      for (var doc in allDocs) {
        final data = doc.data();
        final chatId = data['chatId'] as String?;
        if (chatId == null) continue;

        chatIds.add(chatId);

        // Get the latest message for this chat
        if (!latestMessages.containsKey(chatId)) {
          latestMessages[chatId] = doc;
        } else {
          final existingTime = latestMessages[chatId]!.data()['createdAt'] as Timestamp?;
          final currentTime = data['createdAt'] as Timestamp?;
          if (currentTime != null &&
              (existingTime == null || currentTime.compareTo(existingTime) > 0)) {
            latestMessages[chatId] = doc;
          }
        }
      }

      // Build chat list with other user IDs
      final List<Map<String, dynamic>> chats = [];

      for (var chatId in chatIds) {
        final parts = chatId.split('_');
        if (parts.length != 2) continue;

        final otherUserId = parts[0] == currentUid ? parts[1] : parts[0];

        final latestMessage = latestMessages[chatId];
        if (latestMessage != null) {
          final data = latestMessage.data();
          chats.add({
            'otherUserId': otherUserId,
            'lastMessage': data['text'] as String? ?? '',
          });
        }
      }

      // Sort by latest message timestamp
      chats.sort((a, b) {
        final aChatId = chatIds.firstWhere(
            (id) => id.contains(a['otherUserId'] as String),
            orElse: () => '');
        final bChatId = chatIds.firstWhere(
            (id) => id.contains(b['otherUserId'] as String),
            orElse: () => '');

        final aDoc = latestMessages[aChatId];
        final bDoc = latestMessages[bChatId];
        final aTime = aDoc?.data()['createdAt'] as Timestamp?;
        final bTime = bDoc?.data()['createdAt'] as Timestamp?;
        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return 1;
        if (bTime == null) return -1;
        return bTime.compareTo(aTime);
      });

      controller.add(chats);
    }

    StreamSubscription? fromSub;
    StreamSubscription? toSub;

    fromSub = fromStream.listen((snap) {
      fromSnapshot = snap;
      processSnapshots();
    });

    toSub = toStream.listen((snap) {
      toSnapshot = snap;
      processSnapshots();
    });

    controller.onCancel = () {
      fromSub?.cancel();
      toSub?.cancel();
    };

    return controller.stream;
  }
}
