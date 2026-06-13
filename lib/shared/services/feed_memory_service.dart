import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../features/profile/models/profile_model.dart';
import 'auth_service.dart';

/// Feed-memory entry stored at users/{uid}/feed_memory/{targetUid}.
class FeedMemoryEntry {
  const FeedMemoryEntry({
    required this.targetUid,
    required this.action,
    required this.timestamp,
    required this.recycleCount,
  });

  final String targetUid;
  final String action;
  final DateTime timestamp;
  final int recycleCount;

  bool get isLike => action == 'like';
  bool get isPass => action == 'pass';
}

class _RecyclableProfile {
  const _RecyclableProfile({
    required this.profile,
    required this.recycleCount,
    required this.passedAt,
  });

  final AmityProfile profile;
  final int recycleCount;
  final DateTime passedAt;
}

/// Post-ranking feed layer: hides recent passes, never resurfaces likes/matches,
/// and gradually recycles old passes when the feed runs low.
///
/// Does not modify recommendation ranking — call [applyFeedMemory] after
/// [RecommendationService] returns ranked profiles.
class FeedMemoryService {
  FeedMemoryService._();
  static final FeedMemoryService instance = FeedMemoryService._();
  factory FeedMemoryService() => instance;

  static const Duration passCooldown = Duration(hours: 48);
  static const int healthyFreshThreshold = 30;
  static const int mediumFreshThreshold = 10;
  static const int mediumRecycleBatchSize = 15;

  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  AuthService get _authService => AuthService();

  Map<String, FeedMemoryEntry>? _cache;
  String? _cacheUid;

  CollectionReference<Map<String, dynamic>> _feedMemoryCollection(String uid) =>
      _db.collection('users').doc(uid).collection('feed_memory');

  void _invalidateCache() {
    _cache = null;
    _cacheUid = null;
  }

  /// Record a like — profile never returns to the feed.
  Future<void> recordLike(String targetUid) async {
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null || targetUid.isEmpty || currentUid == targetUid) {
      return;
    }

    try {
      await _feedMemoryCollection(currentUid).doc(targetUid).set({
        'action': 'like',
        'timestamp': FieldValue.serverTimestamp(),
        'recycleCount': 0,
      }, SetOptions(merge: true));

      _upsertCacheEntry(
        currentUid,
        FeedMemoryEntry(
          targetUid: targetUid,
          action: 'like',
          timestamp: DateTime.now(),
          recycleCount: 0,
        ),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FeedMemoryService] recordLike failed: $e');
      }
    }
  }

  /// Record a pass — hidden for 48h, then eligible for recycle pool.
  /// Re-passing a recycled profile increments [recycleCount].
  Future<void> recordPass(String targetUid) async {
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null || targetUid.isEmpty || currentUid == targetUid) {
      return;
    }

    try {
      final docRef = _feedMemoryCollection(currentUid).doc(targetUid);
      final existing = await docRef.get();
      var recycleCount = 0;

      if (existing.exists) {
        final data = existing.data();
        final priorAction = data?['action']?.toString() ?? '';
        final priorCount = (data?['recycleCount'] as num?)?.toInt() ?? 0;

        if (priorAction == 'pass') {
          recycleCount = priorCount + 1;
        }
      }

      await docRef.set({
        'action': 'pass',
        'timestamp': FieldValue.serverTimestamp(),
        'recycleCount': recycleCount,
      }, SetOptions(merge: true));

      _upsertCacheEntry(
        currentUid,
        FeedMemoryEntry(
          targetUid: targetUid,
          action: 'pass',
          timestamp: DateTime.now(),
          recycleCount: recycleCount,
        ),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FeedMemoryService] recordPass failed: $e');
      }
    }
  }

  void _upsertCacheEntry(String uid, FeedMemoryEntry entry) {
    if (_cacheUid != uid) {
      _cache = {};
      _cacheUid = uid;
    }
    _cache![entry.targetUid] = entry;
  }

  Future<Map<String, FeedMemoryEntry>> _loadFeedMemory(String uid) async {
    if (_cacheUid == uid && _cache != null) {
      return _cache!;
    }

    final memory = <String, FeedMemoryEntry>{};
    try {
      final snapshot = await _feedMemoryCollection(uid).get();
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final action = data['action']?.toString() ?? '';
        if (action != 'like' && action != 'pass') continue;

        final timestampRaw = data['timestamp'];
        DateTime timestamp;
        if (timestampRaw is Timestamp) {
          timestamp = timestampRaw.toDate();
        } else {
          timestamp = DateTime.fromMillisecondsSinceEpoch(0);
        }

        memory[doc.id] = FeedMemoryEntry(
          targetUid: doc.id,
          action: action,
          timestamp: timestamp,
          recycleCount: (data['recycleCount'] as num?)?.toInt() ?? 0,
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FeedMemoryService] loadFeedMemory failed: $e');
      }
    }

    _cache = memory;
    _cacheUid = uid;
    return memory;
  }

  /// Applies feed-memory rules to [rankedProfiles] without changing rank order
  /// within each segment (fresh vs recycled).
  Future<List<AmityProfile>> applyFeedMemory(
    List<AmityProfile> rankedProfiles,
  ) async {
    if (rankedProfiles.isEmpty) return rankedProfiles;

    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) return rankedProfiles;

    final memory = await _loadFeedMemory(currentUid);
    if (memory.isEmpty) return rankedProfiles;

    final now = DateTime.now();
    final fresh = <AmityProfile>[];
    final recyclable = <_RecyclableProfile>[];

    for (final profile in rankedProfiles) {
      final entry = memory[profile.id];
      if (entry == null) {
        fresh.add(profile);
        continue;
      }

      if (entry.isLike) {
        continue;
      }

      if (entry.isPass) {
        final elapsed = now.difference(entry.timestamp);
        if (elapsed < passCooldown) {
          continue;
        }

        recyclable.add(
          _RecyclableProfile(
            profile: profile,
            recycleCount: entry.recycleCount,
            passedAt: entry.timestamp,
          ),
        );
      }
    }

    recyclable.sort((a, b) {
      final countCompare = a.recycleCount.compareTo(b.recycleCount);
      if (countCompare != 0) return countCompare;
      return a.passedAt.compareTo(b.passedAt);
    });

    final List<AmityProfile> result;
    if (fresh.length > healthyFreshThreshold) {
      result = fresh;
      if (kDebugMode) {
        debugPrint(
          '[FeedMemoryService] Healthy feed: fresh=${fresh.length}, '
          'recycled=0, hidden=${rankedProfiles.length - fresh.length - recyclable.length}',
        );
      }
    } else if (fresh.length >= mediumFreshThreshold) {
      final recycleBatch = recyclable.take(mediumRecycleBatchSize).toList();
      result = [
        ...fresh,
        ...recycleBatch.map((entry) => entry.profile),
      ];
      if (kDebugMode) {
        debugPrint(
          '[FeedMemoryService] Medium feed: fresh=${fresh.length}, '
          'recycled=${recycleBatch.length}, pool=${recyclable.length}',
        );
      }
    } else {
      result = [
        ...fresh,
        ...recyclable.map((entry) => entry.profile),
      ];
      if (kDebugMode) {
        debugPrint(
          '[FeedMemoryService] Low feed: fresh=${fresh.length}, '
          'recycled=${recyclable.length}',
        );
      }
    }

    return result;
  }

  /// Clears in-memory cache (e.g. on sign-out).
  void clearCache() => _invalidateCache();
}
