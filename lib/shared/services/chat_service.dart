import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_service.dart';
import 'match_service.dart';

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

    // Optimistic timestamp for instant UI updates
    final now = DateTime.now();
    final clientNow = Timestamp.fromDate(now); // Client timestamp for instant UI
    final serverNow = FieldValue.serverTimestamp(); // Server timestamp for consistency

    // Get match status once
    final isMatched = await MatchService().areMatched(currentUid, otherUserId);

    // Retry logic: attempt up to 3 times with exponential backoff
    int attempts = 0;
    const maxAttempts = 3;
    
    while (attempts < maxAttempts) {
      try {
        // Create a batch to write both message and chat list updates
        final batch = _firestore.batch();
        
        // 1. Add the message to messages collection
        final messageRef = _messagesCollection.doc();
        batch.set(messageRef, {
          'chatId': chatId,
          'from': currentUid,
          'to': otherUserId,
          'text': trimmedText,
          
          // Optimistic timestamp for instant UI updates
          'createdAt': clientNow, // Client-side timestamp (instant)
          'serverCreatedAt': serverNow, // Server-side timestamp (consistency)
        });
        
        // 2. Update sender's chat list with optimistic timestamp and match status
        batch.set(
          _firestore
              .collection('userChats')
              .doc(currentUid)
              .collection('chats')
              .doc(otherUserId),
          {
            'otherUserId': otherUserId,
            'lastMessage': trimmedText,

            // 🔥 THIS IS THE KEY: Both timestamps for instant UI + consistency
            'lastMessageAt': clientNow,        // instant UI (optimistic)
            'serverLastMessageAt': serverNow,  // eventual consistency

            'unreadCount': 0,
            'isMatched': isMatched, // ✅ Store match status in chat document
          },
          SetOptions(merge: true),
        );

        // 3. Update receiver's chat list with optimistic timestamp and match status
        batch.set(
          _firestore
              .collection('userChats')
              .doc(otherUserId)
              .collection('chats')
              .doc(currentUid),
          {
            'otherUserId': currentUid,
            'lastMessage': trimmedText,

            // 🔥 SAME HERE: Both timestamps for instant UI + consistency
            'lastMessageAt': clientNow,        // instant UI (optimistic)
            'serverLastMessageAt': serverNow,  // eventual consistency

            'unreadCount': FieldValue.increment(1),
            'isMatched': isMatched, // ✅ Store match status in chat document
          },
          SetOptions(merge: true),
        );

        await batch.commit();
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
        .orderBy('createdAt', descending: false) // Now works because createdAt is NEVER null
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
  /// ✅ TEMPORARY WORKAROUND: Manual sorting while fixing Firestore index issue
  Stream<List<Map<String, dynamic>>> getChats() {
    final uid = _authService.currentUser?.uid;
    if (uid == null) return const Stream.empty();

    return _firestore
        .collection('userChats')
        .doc(uid)
        .collection('chats')
        .snapshots() // ⚠️ TEMPORARY: Remove orderBy to prevent Firestore index error
        .asyncMap((snapshot) async {
          final List<Map<String, dynamic>> chats = [];

          for (final doc in snapshot.docs) {
            final data = doc.data();
            final otherUserId = data['otherUserId'] as String?;

            if (otherUserId == null || otherUserId.isEmpty) continue;

            // Use stored isMatched or check dynamically
            final isMatched = data['isMatched'] as bool? ?? 
                             await MatchService().areMatched(uid, otherUserId);
            final lastMessageAt = data['lastMessageAt'] as Timestamp?;

            chats.add({
              'otherUserId': otherUserId,
              'lastMessage': data['lastMessage'] ?? '',
              'lastMessageAt': lastMessageAt,
              'serverLastMessageAt': data['serverLastMessageAt'],
              'unreadCount': data['unreadCount'] ?? 0,
              'isMatched': isMatched,
            });
          }

          // Manual sorting in Dart (temporary workaround)
          chats.sort((a, b) {
            final aTime = a['lastMessageAt'] as Timestamp?;
            final bTime = b['lastMessageAt'] as Timestamp?;
            
            // Handle null values (old documents without lastMessageAt)
            if (aTime == null && bTime == null) return 0;
            if (aTime == null) return 1; // Nulls at bottom
            if (bTime == null) return -1; // Nulls at bottom
            
            return bTime.compareTo(aTime); // Descending order
          });

          return chats;
        });
  }

  /// 🔧 UTILITY: Fix old chat documents missing lastMessageAt
  /// Run this once to migrate old data
  Future<void> migrateOldChats() async {
    try {
      final uid = _authService.currentUser?.uid;
      if (uid == null) return;

      final chatsCollection = _firestore
          .collection('userChats')
          .doc(uid)
          .collection('chats');
      
      final snapshot = await chatsCollection.get();
      
      final batch = _firestore.batch();
      int count = 0;
      
      for (final doc in snapshot.docs) {
        final data = doc.data();
        
        // If missing lastMessageAt, add a default timestamp
        if (!data.containsKey('lastMessageAt')) {
          batch.update(doc.reference, {
            'lastMessageAt': Timestamp.fromDate(DateTime(2024, 1, 1)), // Default old date
          });
          count++;
        }
      }
      
      if (count > 0) {
        await batch.commit();
        print('✅ Migrated $count old chat documents for user $uid');
      }
    } catch (e) {
      // Silently fail migration
    }
  }
}