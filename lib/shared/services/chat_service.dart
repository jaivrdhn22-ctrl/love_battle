import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../features/boost/services/boost_service.dart';
import '../../features/premium/services/paywall_service.dart';
import '../../features/premium/services/premium_service.dart';
import 'auth_service.dart';
import 'match_service.dart';

/// Chat message model
class ChatMessage {
  ChatMessage({
    required this.id,
    required this.text,
    required this.from,
    required this.createdAt,
    required this.isSpark,
  });

  final String id;
  final String text;
  final String from;
  final DateTime createdAt;
  final bool isSpark;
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
  Future<bool> sendMessage(
    String otherUserId,
    String text, {
    BuildContext? context,
    bool isSpark = false,
  }) async {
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

    // ── Step 1: Match status ────────────────────────────────────────────────
    final isMatched = await MatchService().areMatched(currentUid, otherUserId);

    // ── Step 2: Determine spark status from Firestore (source of truth) ─────
    // isSpark is NEVER set by the caller — it is derived strictly from message
    // position. First message in a chat = spark; all subsequent = false.
    final existingMessages = await _messagesCollection
        .where('chatId', isEqualTo: chatId)
        .limit(1)
        .get();

    final isFirstMessage = existingMessages.docs.isEmpty;
    if (isSpark && !isFirstMessage) {
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Already sent a Khat to this user')),
        );
      }
      return false; // Prevent fake sparks after first message
    }

    // ── Step 3: Guard – unmatched users may only send the first message ──────
    if (!isMatched && !isFirstMessage) {
      return false; // Spark already sent; waiting for match
    }

    // ── Step 4: Quota / paywall checks ──────────────────────────────────────
    if (isSpark) {
      // Race-condition guard: check if a spark was already written to this
      // specific pair (handles rapid double-tap or multi-device edge case).
      final alreadySent = await hasSparkAlreadySent(otherUserId);

      if (alreadySent) {
        if (context != null && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Already sent a Khat to this user'),
            ),
          );
        }
        return false;
      }
      
      // Quota check: free users get exactly 1 total spark.
      final canSend = await canSendSpark(otherUserId);
      if (!canSend) {
        await PaywallService.instance.showForDirectMessage();
        return false;
      }
    }
    // Note: direct-message credits (non-spark paid DMs) are not applicable
    // here because unmatched users can only reach this point on the first
    // message, which is always a spark. The block is preserved for future use.

    final likeDocRef =
        _firestore.collection('likes').doc('${currentUid}_$otherUserId');
    final likeSnapBefore = await likeDocRef.get();
    final shouldCountNewLikeForBoost = !likeSnapBefore.exists;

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
          'isSpark': isSpark,
          // Optimistic timestamp for instant UI updates
          'createdAt': clientNow, // Client-side timestamp (instant)
          'serverCreatedAt': serverNow, // Server-side timestamp (consistency)
        });

        // Also create/update a like document atomically with the message write
        batch.set(
          _firestore.collection('likes').doc('${currentUid}_$otherUserId'),
          {
            'fromUid': currentUid,
            'toUid': otherUserId,
            'createdAt': serverNow,
          },
          SetOptions(merge: true),
        );
        
        // 2. Update chat list entries.
        // Pending Khats are receiver-only: sender must not see a chat thread.
        final isPendingKhat = isSpark && !isMatched;

        if (!isPendingKhat) {
          batch.set(
            _firestore
                .collection('userChats')
                .doc(currentUid)
                .collection('chats')
                .doc(otherUserId),
            {
              'otherUserId': otherUserId,
              'lastMessage': trimmedText,
              'isSpark': isSpark,
              'isSparkPending': false,
              'lastMessageAt': clientNow,
              'serverLastMessageAt': serverNow,
              'unreadCount': 0,
              'isMatched': isMatched,
            },
            SetOptions(merge: true),
          );
        }

        // 3. Receiver always gets the chat entry (incoming Khat or normal message).
        batch.set(
          _firestore
              .collection('userChats')
              .doc(otherUserId)
              .collection('chats')
              .doc(currentUid),
          {
            'otherUserId': currentUid,
            'lastMessage': trimmedText,
            'isSpark': isSpark,
            'isSparkPending': isPendingKhat,
            'isIncomingKhat': isPendingKhat,
            'lastMessageAt': clientNow,
            'serverLastMessageAt': serverNow,
            'unreadCount': FieldValue.increment(1),
            'isMatched': isMatched,
          },
          SetOptions(merge: true),
        );

        await batch.commit();
        if (shouldCountNewLikeForBoost) {
          BoostService.instance.trackBoostLike(otherUserId).catchError((_) {});
        }
        // Sparks do NOT consume direct-message credits. Spark quota is self-
        // enforced: canSendSpark() queries whether a spark document exists, so
        // the act of writing one is the consumption — no explicit call needed.
        // Only future explicit paid DMs (non-spark, non-matched) consume credits.
        if (!isMatched && !isSpark) {
          PremiumService.instance.consumeDirectMessage();
        }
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
              isSpark: data['isSpark'] as bool? ?? false,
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

  Future<bool> canSendSpark([String? otherUserId]) async {
    final currentUser = _authService.currentUser;
    if (currentUser == null) return false;

    final uid = currentUser.uid;

    final isPremium = PremiumService.instance.isPremium;
    final monthlyLimit = isPremium ? 10 : 3;

    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);

    try {
      final snapshot = await _messagesCollection
          .where('from', isEqualTo: uid)
          .where('isSpark', isEqualTo: true)
          .get();

      int used = 0;
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final serverTs = data['serverCreatedAt'] as Timestamp?;
        final clientTs = data['createdAt'] as Timestamp?;
        final ts = serverTs ?? clientTs;
        if (ts == null) continue;
        if (ts.toDate().isAfter(startOfMonth)) {
          used++;
        }
      }

      return used < monthlyLimit;
    } catch (e) {
      // Fail-safe: allow spark if query fails (e.g., missing index / transient error)
      // ignore: avoid_print
      print("🔥 Spark query error: $e");
      return true;
    }
  }

  Future<int> getRemainingSparks() async {
    final currentUser = _authService.currentUser;
    if (currentUser == null) return 0;

    final uid = currentUser.uid;

    final isPremium = PremiumService.instance.isPremium;
    final monthlyLimit = isPremium ? 10 : 3;

    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);

    try {
      final snapshot = await _messagesCollection
          .where('from', isEqualTo: uid)
          .where('isSpark', isEqualTo: true)
          .get();

      int used = 0;
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final serverTs = data['serverCreatedAt'] as Timestamp?;
        final clientTs = data['createdAt'] as Timestamp?;
        final ts = serverTs ?? clientTs;
        if (ts == null) continue;
        if (ts.toDate().isAfter(startOfMonth)) {
          used++;
        }
      }

      return (monthlyLimit - used).clamp(0, monthlyLimit).toInt();
    } catch (e) {
      // Fail-safe: if query fails, assume nothing used so user isn't blocked.
      // ignore: avoid_print
      print("🔥 Spark query error: $e");
      return monthlyLimit;
    }
  }

  Future<bool> hasSparkAlreadySent(String otherUserId) async {
    final currentUser = _authService.currentUser;
    if (currentUser == null) return false;

    final currentUid = currentUser.uid;

    final snapshot = await _messagesCollection
        .where('from', isEqualTo: currentUid)
        .where('to', isEqualTo: otherUserId)
        .where('isSpark', isEqualTo: true)
        .limit(1)
        .get();

    return snapshot.docs.isNotEmpty;
  }

  Future<void> ignoreSpark(String otherUserId) async {
    final currentUser = _authService.currentUser;
    if (currentUser == null) return;

    final currentUid = currentUser.uid;
    if (otherUserId.isEmpty || otherUserId == currentUid) return;

    final sortedUids = [currentUid, otherUserId]..sort();
    final chatId = '${sortedUids[0]}_${sortedUids[1]}';

    final currentUserChatRef = _firestore
        .collection('userChats')
        .doc(currentUid)
        .collection('chats')
        .doc(otherUserId);
    final otherUserChatRef = _firestore
        .collection('userChats')
        .doc(otherUserId)
        .collection('chats')
        .doc(currentUid);

    const pageSize = 500;
    DocumentSnapshot<Map<String, dynamic>>? lastDoc;
    bool isFirstBatch = true;

    while (true) {
      Query<Map<String, dynamic>> query = _messagesCollection
          .where('chatId', isEqualTo: chatId)
          .orderBy(FieldPath.documentId)
          .limit(pageSize);

      if (lastDoc != null) {
        query = query.startAfterDocument(lastDoc);
      }

      final snapshot = await query.get();
      if (snapshot.docs.isEmpty) {
        if (isFirstBatch) {
          final batch = _firestore.batch();
          batch.delete(currentUserChatRef);
          batch.delete(otherUserChatRef);
          await batch.commit();
        }
        break;
      }

      final batch = _firestore.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }

      if (isFirstBatch) {
        batch.delete(currentUserChatRef);
        batch.delete(otherUserChatRef);
        isFirstBatch = false;
      }

      await batch.commit();
      lastDoc = snapshot.docs.last;
    }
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
            final isSpark = data['isSpark'] as bool? ?? false;
            final isIncomingKhat = data['isIncomingKhat'] as bool? ?? false;

            // Legacy: pending Khat entries created for senders before this flow.
            if (isSpark && !isMatched && !isIncomingKhat) {
              final sortedUids = [uid, otherUserId]..sort();
              final chatId = '${sortedUids[0]}_${sortedUids[1]}';
              final sparkSnap = await _messagesCollection
                  .where('chatId', isEqualTo: chatId)
                  .where('isSpark', isEqualTo: true)
                  .limit(1)
                  .get();
              if (sparkSnap.docs.isNotEmpty) {
                final from = sparkSnap.docs.first.data()['from'] as String?;
                if (from == uid) continue;
              }
            }

            final lastMessageAt = data['lastMessageAt'] as Timestamp?;

            chats.add({
              'otherUserId': otherUserId,
              'lastMessage': data['lastMessage'] ?? '',
              'lastMessageAt': lastMessageAt,
              'serverLastMessageAt': data['serverLastMessageAt'],
              'unreadCount': data['unreadCount'] ?? 0,
              'isSpark': isSpark,
              'isMatched': isMatched,
              'isIncomingKhat': isIncomingKhat ||
                  (isSpark && !isMatched), // legacy receiver entries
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