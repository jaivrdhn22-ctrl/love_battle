import 'dart:async';
import 'dart:collection';
import 'package:flutter/foundation.dart';

import '../../profile/models/profile_model.dart' show AmityProfile;
import '../data/models/music_package_model.dart';
import '../data/models/profile_music_model.dart';
import '../data/services/music_api_service.dart';
import '../utils/profile_music_mapper.dart';

/// Industrial-grade audio preload manager for AMOR.
///
/// Responsibilities:
/// • Preload upcoming tracks when user swipes profiles
/// • Maintain LRU cache of prepared music packages
/// • Deduplicate in-flight network requests
/// • Never block UI thread
class AudioPreloadManager {
  AudioPreloadManager._internal();

  /// Singleton instance
  static final AudioPreloadManager instance = AudioPreloadManager._internal();

  /// How many profiles ahead to preload (N+1 … N+[_preloadAhead])
  static const int _preloadAhead = 2;

  /// Maximum cached tracks in memory
  static const int maxCachedTracks = 6;

  /// LRU cache using insertion order
  final LinkedHashMap<String, MusicPackage> _cache =
      LinkedHashMap<String, MusicPackage>();

  /// Shared in-flight futures per trackId (preload + playback reuse)
  final Map<String, Future<MusicPackage?>> _pendingByTrackId = {};

  @visibleForTesting
  int get cachedCount => _cache.length;

  // ─────────────────────────────────────────────────────────────
  // PUBLIC API
  // ─────────────────────────────────────────────────────────────

  /// Preloads the next [_preloadAhead] profiles on the Discover deck.
  ///
  /// Uses the full [profiles] list so indices match [_FullScreenSwipeView].
  /// Fire-and-forget — never blocks the UI.
  void preloadDiscoverDeck(List<AmityProfile> profiles, int currentIndex) {
    if (profiles.isEmpty) return;

    Future.microtask(() {
      final int end = (currentIndex + _preloadAhead + 1).clamp(
        0,
        profiles.length,
      );

      for (int i = currentIndex + 1; i < end; i++) {
        final music = profileMusicFromAmity(profiles[i]);
        if (music == null) continue;
        _schedulePreload(music);
      }
    });
  }

  /// Schedules preloading of upcoming profile tracks from a music-only list.
  ///
  /// Prefer [preloadDiscoverDeck] when you have the full Discover deck.
  void preloadProfiles(List<ProfileMusic> profiles, int currentIndex) {
    if (profiles.isEmpty) return;

    Future.microtask(() {
      final int end = (currentIndex + _preloadAhead + 1).clamp(
        0,
        profiles.length,
      );

      for (int i = currentIndex + 1; i < end; i++) {
        _schedulePreload(profiles[i]);
      }
    });
  }

  /// Returns cached [MusicPackage] if available.
  Future<MusicPackage?> getCachedTrack(String trackId) async {
    final MusicPackage? package = _cache[trackId];

    if (package != null) {
      debugPrint('[AUDIO_PRELOAD] CACHE_HIT trackId=$trackId');
      _promote(trackId, package);
      return package;
    }

    debugPrint('[AUDIO_PRELOAD] CACHE_MISS trackId=$trackId');
    return null;
  }

  /// Cache-first prepare: returns cache, waits on in-flight load, or fetches once.
  Future<MusicPackage?> getOrPrepare(ProfileMusic music) {
    final trackId = music.trackId.trim();
    final videoId = music.prepareVideoId.trim();

    if (trackId.isEmpty || videoId.isEmpty) {
      return Future.value(null);
    }

    final cached = _cache[trackId];
    if (cached != null) {
      debugPrint('[AUDIO_PRELOAD] CACHE_HIT trackId=$trackId');
      _promote(trackId, cached);
      return Future.value(cached);
    }

    return _ensureLoaded(trackId, videoId);
  }

  /// Evicts oldest cache entries
  void clearOldCache() {
    while (_cache.length > maxCachedTracks) {
      final String oldestKey = _cache.keys.first;
      _cache.remove(oldestKey);
      debugPrint('[AUDIO_PRELOAD] EVICTED trackId=$oldestKey');
    }
  }

  /// Clears entire cache
  void clearAll() {
    _cache.clear();
    debugPrint('[AUDIO_PRELOAD] CLEAR_ALL cache flushed');
  }

  // ─────────────────────────────────────────────────────────────
  // PRIVATE HELPERS
  // ─────────────────────────────────────────────────────────────

  void _schedulePreload(ProfileMusic music) {
    final trackId = music.trackId.trim();
    final videoId = music.prepareVideoId.trim();

    if (trackId.isEmpty || videoId.isEmpty) return;
    if (_cache.containsKey(trackId)) return;
    if (_pendingByTrackId.containsKey(trackId)) return;

    unawaited(_ensureLoaded(trackId, videoId));
  }

  Future<MusicPackage?> _ensureLoaded(String trackId, String videoId) {
    final cached = _cache[trackId];
    if (cached != null) {
      _promote(trackId, cached);
      return Future.value(cached);
    }

    final existing = _pendingByTrackId[trackId];
    if (existing != null) {
      debugPrint('[AUDIO_PRELOAD] IN_FLIGHT_REUSE trackId=$trackId');
      return existing;
    }

    final future = _loadTrack(trackId, videoId);
    _pendingByTrackId[trackId] = future;
    future.whenComplete(() {
      if (identical(_pendingByTrackId[trackId], future)) {
        _pendingByTrackId.remove(trackId);
      }
    });
    return future;
  }

  /// Loads track from backend and caches result.
  Future<MusicPackage?> _loadTrack(String trackId, String videoId) async {
    debugPrint(
      '[AUDIO_PRELOAD] PRELOAD_START trackId=$trackId videoId=$videoId',
    );

    try {
      final MusicPackage? package =
          await MusicApiService.prepareTrack(videoId);

      if (package == null) {
        debugPrint(
          '[AUDIO_PRELOAD] PRELOAD_ERROR trackId=$trackId (null response)',
        );
        return null;
      }

      _store(trackId, package);

      debugPrint(
        '[AUDIO_PRELOAD] PRELOAD_COMPLETE trackId=$trackId '
        'streamUrl=${package.streamUrl}',
      );
      return package;
    } catch (e, stack) {
      debugPrint(
        '[AUDIO_PRELOAD] PRELOAD_ERROR trackId=$trackId error=$e',
      );

      debugPrintStack(
        stackTrace: stack,
        label: 'AudioPreloadManager._loadTrack',
      );
      return null;
    }
  }

  /// Stores package and enforces cache size
  void _store(String trackId, MusicPackage package) {
    if (_cache.containsKey(trackId)) return;

    _cache[trackId] = package;
    clearOldCache();
  }

  /// Promote cache entry to most recently used
  void _promote(String trackId, MusicPackage package) {
    _cache.remove(trackId);
    _cache[trackId] = package;
  }
}
