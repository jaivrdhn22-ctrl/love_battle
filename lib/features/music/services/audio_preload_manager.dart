import 'dart:async';
import 'dart:collection';
import 'package:flutter/foundation.dart';

import '../data/models/music_package_model.dart';
import '../data/models/profile_music_model.dart';
import '../data/services/music_api_service.dart';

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

/// How many tracks ahead to preload
static const int _preloadAhead = 2;

/// Maximum cached tracks in memory
static const int maxCachedTracks = 6;

/// LRU cache using insertion order
final LinkedHashMap<String, MusicPackage> _cache =
LinkedHashMap<String, MusicPackage>();

/// Tracks currently being fetched to prevent duplicate requests
final Set<String> _inFlight = {};

@visibleForTesting
int get cachedCount => _cache.length;

// ─────────────────────────────────────────────────────────────
// PUBLIC API
// ─────────────────────────────────────────────────────────────

/// Schedules preloading of upcoming profile tracks.
///
/// This method is **fire-and-forget** and must never block the UI thread.
Future<void> preloadProfiles(
List<ProfileMusic> profiles,
int currentIndex,
) {
Future.microtask(() {
final int end =
(currentIndex + _preloadAhead + 1).clamp(0, profiles.length);


  for (int i = currentIndex + 1; i < end; i++) {
    final ProfileMusic profile = profiles[i];

    final String? trackId = profile.trackId;
    final String? videoId = profile.videoId;

    if (trackId == null || trackId.isEmpty) continue;
    if (videoId == null || videoId.isEmpty) continue;
    if (_cache.containsKey(trackId)) continue;
    if (_inFlight.contains(trackId)) continue;

    _loadTrack(trackId, videoId);
  }
});

// Return immediately
return Future.value();


}

/// Returns cached MusicPackage if available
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

/// Loads track from backend and caches result
Future<void> _loadTrack(String trackId, String videoId) async {
_inFlight.add(trackId);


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
    return;
  }

  _store(trackId, package);

  debugPrint(
    '[AUDIO_PRELOAD] PRELOAD_COMPLETE trackId=$trackId '
    'streamUrl=${package.streamUrl}',
  );
} catch (e, stack) {
  debugPrint(
    '[AUDIO_PRELOAD] PRELOAD_ERROR trackId=$trackId error=$e',
  );

  debugPrintStack(
    stackTrace: stack,
    label: 'AudioPreloadManager._loadTrack',
  );
} finally {
  _inFlight.remove(trackId);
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
