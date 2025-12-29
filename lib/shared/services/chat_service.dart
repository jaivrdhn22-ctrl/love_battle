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
  /// Safe: handles errors gracefully, prevents crashes, retries on failure
  /// Phase-2: Enhanced with retry logic for better reliability
  Future<bool> sendMessage(String otherUserId, String text) async {
    final currentUser = _authService.currentUser;
    if (currentUser == null) {
      return false; // Silently fail if no user
    }

    final currentUid = currentUser.uid;
    if (currentUid == otherUserId || currentUid.isEmpty || otherUserId.isEmpty) {
      return false; // Silently ignore invalid inputs
    }

    final trimmedText = text.trim();
    if (trimmedText.isEmpty) {
      return false; // Silently ignore empty messages
    }

    // Create chat ID (sorted alphabetically)
    final sortedUids = [currentUid, otherUserId]..sort();
    final chatId = '${sortedUids[0]}_${sortedUids[1]}';

    // Retry logic: attempt up to 3 times with exponential backoff
    int attempts = 0;
    const maxAttempts = 3;
    
    while (attempts < maxAttempts) {
      try {
        await _messagesCollection.add({
          'chatId': chatId,
          'from': currentUid,
          'to': otherUserId,
          'text': trimmedText,
          'createdAt': FieldValue.serverTimestamp(),
        });
        return true; // Success
      } catch (e) {
        attempts++;
        if (attempts >= maxAttempts) {
          // Final attempt failed - silently fail to prevent crashes
          return false;
        }
        // Exponential backoff: wait 100ms, 200ms, 400ms
        await Future.delayed(Duration(milliseconds: 100 * (1 << (attempts - 1))));
      }
    }
    
    return false;
  }

  /// Send "Say Hi" auto message
  /// Safe: only sends once per match, handles errors gracefully, retries on failure
  /// Phase-2: Enhanced with retry logic and better duplicate prevention
  Future<bool> sendSayHi(String otherUserId) async {
    try {
      // Check if message already exists (with timeout to prevent hanging)
      List<ChatMessage> messages = [];
      try {
        messages = await getMessages(otherUserId)
            .timeout(const Duration(seconds: 5))
            .first;
      } catch (e) {
        // Timeout or error - assume no messages exist
        messages = [];
      }
      
      // Check if any message from current user exists
      final currentUid = _authService.currentUser?.uid;
      if (currentUid != null) {
        final hasMessageFromMe = messages.any((msg) => msg.from == currentUid);
        if (hasMessageFromMe) {
          return false; // Already sent
        }
      } else if (messages.isNotEmpty) {
        return false; // Messages exist, don't send
      }

      // Send auto message with retry logic (handled in sendMessage)
      final success = await sendMessage(otherUserId, 'Hey 👋 nice to match with you!');
      return success;
    } catch (e) {
      // Fail safe: return false on error
      return false;
    }
  }

  /// Auto-create chat thread on match
  /// Ensures both users can see the chat immediately
  /// Safe: prevents duplicates, handles errors gracefully, retries on failure
  /// Phase-2: Enhanced with retry logic and explicit chat document creation
  Future<bool> autoCreateChatThread(String otherUserId) async {
    try {
      final currentUser = _authService.currentUser;
      if (currentUser == null) return false;

      final currentUid = currentUser.uid;
      if (currentUid == otherUserId || currentUid.isEmpty || otherUserId.isEmpty) {
        return false;
      }

      // Create chat ID (sorted alphabetically)
      final sortedUids = [currentUid, otherUserId]..sort();
      final chatId = '${sortedUids[0]}_${sortedUids[1]}';

      // Check if chat thread already exists (has messages) with timeout
      try {
        List<ChatMessage> messages = [];
        try {
          messages = await getMessages(otherUserId)
              .timeout(const Duration(seconds: 5))
              .first;
        } catch (e) {
          // Timeout or error - continue to create chat document
          messages = [];
        }
        if (messages.isNotEmpty) {
          return true; // Chat thread already exists
        }
      } catch (e) {
        // Continue to create chat document even if check fails
      }

      // Create chat document in chats collection for both users to see
      // This ensures chat is immediately available even before first message
      final chatsCollection = _firestore.collection('chats');
      final chatRef = chatsCollection.doc(chatId);
      
      // Retry logic: attempt up to 3 times
      int attempts = 0;
      const maxAttempts = 3;
      
      while (attempts < maxAttempts) {
        try {
          // Use transaction to prevent race conditions
          await _firestore.runTransaction((transaction) async {
            final chatDoc = await transaction.get(chatRef);
            
            if (!chatDoc.exists) {
              // Create chat document
              transaction.set(chatRef, {
                'chatId': chatId,
                'users': sortedUids,
                'createdAt': FieldValue.serverTimestamp(),
                'updatedAt': FieldValue.serverTimestamp(),
              });
            }
          });
          return true; // Success
        } catch (e) {
          attempts++;
          if (attempts >= maxAttempts) {
            // Final attempt failed - chat will be created on first message
            return false;
          }
          // Exponential backoff
          await Future.delayed(Duration(milliseconds: 100 * (1 << (attempts - 1))));
        }
      }
      
      return false;
    } catch (e) {
      // Fail safe: silently ignore errors - chat will be created on first message
      return false;
    }
  }

  /// Get messages for a chat with a specific user
  /// Safe: handles errors gracefully, always returns valid stream
  Stream<List<ChatMessage>> getMessages(String otherUserId) {
    final currentUser = _authService.currentUser;
    if (currentUser == null) {
      return Stream.value([]);
    }

    final currentUid = currentUser.uid;
    if (otherUserId.isEmpty) {
      return Stream.value([]);
    }

    final sortedUids = [currentUid, otherUserId]..sort();
    final chatId = '${sortedUids[0]}_${sortedUids[1]}';

    return _messagesCollection
        .where('chatId', isEqualTo: chatId)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) {
      try {
        return snapshot.docs.map((doc) {
          try {
            final data = doc.data();
            final timestamp = data['createdAt'] as Timestamp?;
            return ChatMessage(
              id: doc.id,
              text: data['text'] as String? ?? '',
              from: data['from'] as String? ?? '',
              createdAt: timestamp?.toDate() ?? DateTime.now(),
            );
          } catch (e) {
            // Skip invalid messages
            return null;
          }
        }).whereType<ChatMessage>().toList();
      } catch (e) {
        // Fail safe: return empty list on error
        return <ChatMessage>[];
      }
    }).handleError((error) {
      // Fail safe: return empty list on stream error
      return <ChatMessage>[];
    });
  }

  /// Get the last message for a chat with a specific user
  /// Returns null if no messages exist
  /// Safe: handles errors gracefully
  Stream<String?> getLastMessage(String otherUserId) {
    final currentUser = _authService.currentUser;
    if (currentUser == null) {
      return Stream.value(null);
    }

    final currentUid = currentUser.uid;
    if (otherUserId.isEmpty) {
      return Stream.value(null);
    }

    final sortedUids = [currentUid, otherUserId]..sort();
    final chatId = '${sortedUids[0]}_${sortedUids[1]}';

    return _messagesCollection
        .where('chatId', isEqualTo: chatId)
        .orderBy('createdAt', descending: true)
        .limit(1)
        .snapshots()
        .map((snapshot) {
      try {
        if (snapshot.docs.isEmpty) {
          return null;
        }
        final data = snapshot.docs.first.data();
        return data['text'] as String? ?? null;
      } catch (e) {
        // Fail safe: return null on error
        return null;
      }
    }).handleError((error) {
      // Fail safe: return null on stream error
      return null;
    });
  }

  /// Check if "Say Hi" has been sent (any message exists)
  /// Safe: handles errors gracefully
  Stream<bool> hasSayHiBeenSent(String otherUserId) {
    return getLastMessage(otherUserId).map((message) => message != null && message.isNotEmpty);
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
