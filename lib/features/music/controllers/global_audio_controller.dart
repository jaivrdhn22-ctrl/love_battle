// lib/features/music/controllers/global_audio_controller.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../data/models/profile_music_model.dart';
import '../data/services/music_api_service.dart';
import '../services/audio_preload_manager.dart';

class GlobalAudioController {

  /// ─────────────────────────────────────────────────────────
  /// Singleton
  /// ─────────────────────────────────────────────────────────

  static final GlobalAudioController _instance =
      GlobalAudioController._internal();

  factory GlobalAudioController() => _instance;

  GlobalAudioController._internal() {
    _player = AudioPlayer();
    _attachListeners();
  }

  /// ─────────────────────────────────────────────────────────
  /// Player
  /// ─────────────────────────────────────────────────────────

  late final AudioPlayer _player;

  /// ─────────────────────────────────────────────────────────
  /// State
  /// ─────────────────────────────────────────────────────────

  String?       _currentProfileId;
  ProfileMusic? _currentMusic;

  bool _isMuted    = false;
  bool _isPlaying  = false;
  bool _isDisposed = false;

  /// ─────────────────────────────────────────────────────────
  /// Concurrency control
  ///
  /// _operationQueue — every player mutation is chained onto
  ///   this future so they execute strictly one-at-a-time.
  ///   Errors inside a link are caught so they never break
  ///   the chain.
  ///
  /// _playbackGeneration — incremented before every new play
  ///   or stop. Each async step inside _playProfileMusicInternal
  ///   compares its captured generation to the current value;
  ///   if they differ the work is already obsolete and returns
  ///   immediately, keeping the queue short.
  /// ─────────────────────────────────────────────────────────

  Future<void> _operationQueue = Future<void>.value();
  int          _playbackGeneration = 0;

  /// ─────────────────────────────────────────────────────────
  /// Segment looping
  /// ─────────────────────────────────────────────────────────

  int?  _segmentStartMs;
  int?  _segmentEndMs;
  bool  _isLoopSeeking = false;

  StreamSubscription<Duration>?     _positionSubscription;
  StreamSubscription<PlayerState>?  _stateSubscription;

  /// ─────────────────────────────────────────────────────────
  /// Debounce
  /// ─────────────────────────────────────────────────────────

  Timer? _visibilityDebounce;
  static const Duration _visibilityDebounceDelay =
      Duration(milliseconds: 120);

  /// ─────────────────────────────────────────────────────────
  /// UI notifiers
  /// ─────────────────────────────────────────────────────────

  final ValueNotifier<bool> isMuted   = ValueNotifier(false);
  final ValueNotifier<bool> isPlaying = ValueNotifier(false);

  static const double _targetVolume = 1.0;

  /// ─────────────────────────────────────────────────────────
  /// Operation queue
  ///
  /// All calls go through here.  The .catchError at the tail
  /// ensures one crashed link never poisons the entire chain.
  /// ─────────────────────────────────────────────────────────

  Future<void> _enqueue(Future<void> Function() op) {
    // Chain the new operation after whatever is already running.
    // Using a local capture so callers can optionally await the
    // specific link (stopForSwipe does not need to; stop() does).
    final next = _operationQueue.then((_) async {
      if (_isDisposed) return;
      try {
        await op();
      } catch (e, st) {
        if (kDebugMode) {
          debugPrint('[Music] Queue operation failed: $e\n$st');
        }
        // Always recover the player to a clean idle state so the
        // next operation in the chain can proceed safely.
        await _hardReset();
      }
    // Swallow any error that somehow escapes the inner try so the
    // chain itself is never left in a rejected state.
    }).catchError((_) {});

    _operationQueue = next;
    return next;
  }

  /// ─────────────────────────────────────────────────────────
  /// Player listeners
  /// ─────────────────────────────────────────────────────────

  void _attachListeners() {
    _positionSubscription = _player.positionStream.listen(
      _handlePositionUpdate,
    );

    _stateSubscription = _player.playerStateStream.listen((state) {
      final nowPlaying =
          state.processingState == ProcessingState.ready && state.playing;
      if (_isPlaying != nowPlaying) {
        _isPlaying = nowPlaying;
        isPlaying.value = nowPlaying;
      }
    });
  }

  /// ─────────────────────────────────────────────────────────
  /// Segment-loop handler
  /// ─────────────────────────────────────────────────────────

  void _handlePositionUpdate(Duration position) {
    if (_segmentStartMs == null || _segmentEndMs == null) return;
    if (_isDisposed || !_isPlaying || _isLoopSeeking) return;

    if (position.inMilliseconds >= _segmentEndMs! - 50) {
      _isLoopSeeking = true;
      _player
          .seek(Duration(milliseconds: _segmentStartMs!))
          .catchError((_) {})
          .whenComplete(() => _isLoopSeeking = false);
    }
  }

  /// ─────────────────────────────────────────────────────────
  /// Discover entry — debounced profile visibility
  /// ─────────────────────────────────────────────────────────

  Future<void> onProfileVisible(
    String profileId,
    ProfileMusic? music, {
    List<ProfileMusic> allProfiles = const [],
    int currentIndex = 0,
  }) async {
    if (_isDisposed) return;

    // Cancel any pending debounce from a previous rapid swipe.
    _visibilityDebounce?.cancel();

    _visibilityDebounce = Timer(_visibilityDebounceDelay, () {
      if (_isDisposed) return;

      if (music == null) {
        // Profile has no music — stop whatever is playing.
        _invalidateAndEnqueueStop();
        return;
      }

      // Guard: same track is already playing — nothing to do.
      if (_currentProfileId == profileId &&
          _isPlaying &&
          _currentMusic?.trackId == music.trackId) {
        return;
      }

      // Increment generation here (in the debounce callback, not at
      // swipe time) so that we only invalidate stale work once we are
      // actually committed to a new profile.
      _playbackGeneration++;
      final generation = _playbackGeneration;

      _enqueue(() => _playProfileMusicInternal(
            profileId,
            music,
            generation: generation,
            allProfiles: allProfiles,
            currentIndex: currentIndex,
          ));
    });
  }

  /// ─────────────────────────────────────────────────────────
  /// Public play entry (called externally when needed)
  /// ─────────────────────────────────────────────────────────

  Future<void> playProfileMusic(
    String profileId,
    ProfileMusic music, {
    List<ProfileMusic> allProfiles = const [],
    int currentIndex = 0,
  }) {
    if (_isDisposed) return Future<void>.value();

    _playbackGeneration++;
    final generation = _playbackGeneration;

    return _enqueue(() => _playProfileMusicInternal(
          profileId,
          music,
          generation: generation,
          allProfiles: allProfiles,
          currentIndex: currentIndex,
        ));
  }

  /// ─────────────────────────────────────────────────────────
  /// Core playback — always runs inside the operation queue
  ///
  /// Every await is followed by a generation check.  If the
  /// generation has moved on (swipe happened mid-fetch) the
  /// method returns immediately without touching the player,
  /// and the queued stop/play for the new profile takes over.
  /// ─────────────────────────────────────────────────────────

  Future<void> _playProfileMusicInternal(
    String profileId,
    ProfileMusic music, {
    required int generation,
    List<ProfileMusic> allProfiles = const [],
    int currentIndex = 0,
  }) async {

    // ── 1. Hard-stop the player before doing anything else ──────────────
    await _stopPlayer();

    if (_isStale(generation)) return;

    // ── 2. Commit state only after confirming we are still valid ─────────
    _currentProfileId = profileId;
    _currentMusic     = music;

    // ── 3. Fire-and-forget preload for neighbouring profiles ─────────────
    if (allProfiles.isNotEmpty) {
      unawaited(
        AudioPreloadManager.instance
            .preloadProfiles(allProfiles, currentIndex),
      );
    }

    // ── 4. Cache-first track resolution ──────────────────────────────────
    var musicPackage =
        await AudioPreloadManager.instance.getCachedTrack(music.trackId);

    if (_isStale(generation)) return;

    if (musicPackage == null) {
      if (kDebugMode) {
        debugPrint('[Music] Cache miss → fetching ${music.trackId}');
      }
      musicPackage = await MusicApiService.prepareTrack(music.trackId);
    }

    if (_isStale(generation)) return;
    if (musicPackage == null) return;

    final streamUrl = musicPackage.streamUrl;
    if (streamUrl.isEmpty) return;

    // ── 5. Configure player ───────────────────────────────────────────────
    await _player.setLoopMode(LoopMode.off);

    if (_isStale(generation)) return;

    // Honour mute state from the very first frame — no pop.
    await _player.setVolume(_isMuted ? 0.0 : _targetVolume);

    if (_isStale(generation)) return;

    await _player.setAudioSource(
      AudioSource.uri(Uri.parse(streamUrl)),
    );
    await _player.processingStateStream
        .firstWhere((state) => state == ProcessingState.ready);
    _segmentStartMs = music.startMs;
    _segmentEndMs   = music.startMs + music.durationMs;
    
    await _player.seek(
      Duration(milliseconds: music.startMs),
    );
    
    if (_isStale(generation)) return;

  

    

    // ── 7. Play ───────────────────────────────────────────────────────────
    await _player.play();

    // State notifier is updated via playerStateStream listener;
    // force-set here as an immediate hint for the UI.
    if (!_isStale(generation)) {
      isPlaying.value = true;
    }
    if (!_isStale(generation) && _segmentStartMs != null) {
      final currentPos = _player.position.inMilliseconds;

      if (currentPos < _segmentStartMs! - 100) {
        await _player.seek(
          Duration(milliseconds: _segmentStartMs!),
        );
      }
    }
    if (kDebugMode) {
      debugPrint('[Music] ▶ Playing profile=$profileId trackId=${music.trackId}');
    }
  }

  /// ─────────────────────────────────────────────────────────
  /// Generation staleness check
  /// ─────────────────────────────────────────────────────────

  bool _isStale(int generation) =>
      _isDisposed || generation != _playbackGeneration;

  /// ─────────────────────────────────────────────────────────
  /// stopForSwipe — called by the swipe gesture recogniser
  ///
  /// Must be FAST.  We immediately:
  ///   (a) cancel any pending debounce so onProfileVisible
  ///       for the old profile cannot fire after the swipe
  ///   (b) increment generation so any in-flight
  ///       _playProfileMusicInternal bails at its next check
  ///   (c) enqueue a lightweight stop — it runs after any
  ///       currently executing queue step finishes (which is
  ///       already bailing due to the generation bump)
  ///
  /// We do NOT await the enqueue here so the gesture handler
  /// returns to the UI immediately.
  /// ─────────────────────────────────────────────────────────

  void stopForSwipe() {
    if (_isDisposed) return;

    _visibilityDebounce?.cancel();
    _playbackGeneration++;           // invalidate all stale async work

    // Snapshot cleared immediately so onProfileVisible guards work.
    _currentProfileId = null;
    _currentMusic     = null;

    // Enqueue (non-awaited) — serialises cleanly behind any tail of
    // the current in-flight operation.
    _enqueue(_stopPlayer);
  }

  /// ─────────────────────────────────────────────────────────
  /// Public stop (awaitable — e.g. on screen dispose)
  /// ─────────────────────────────────────────────────────────

  Future<void> stop() {
    if (_isDisposed) return Future<void>.value();
    _invalidateAndEnqueueStop();
    return _operationQueue;          // caller can await full queue drain
  }

  /// ─────────────────────────────────────────────────────────
  /// Internal helpers
  /// ─────────────────────────────────────────────────────────

  void _invalidateAndEnqueueStop() {
    _visibilityDebounce?.cancel();
    _playbackGeneration++;
    _enqueue(_stopPlayer);
  }

  /// Stops the player and clears all state.
  /// Must only be called from inside the operation queue.
  Future<void> _stopPlayer() async {
    try {
      await _player.stop();
    } catch (_) {}

    _isPlaying        = false;
    isPlaying.value   = false;
    _segmentStartMs   = null;
    _segmentEndMs     = null;
    _currentProfileId = null;
    _currentMusic     = null;
  }

  /// Unconditional player reset used after errors.
  Future<void> _hardReset() async {
    try { await _player.stop(); } catch (_) {}

    _isPlaying        = false;
    isPlaying.value   = false;
    _segmentStartMs   = null;
    _segmentEndMs     = null;
    _currentProfileId = null;
    _currentMusic     = null;
    _isLoopSeeking    = false;
  }

  /// ─────────────────────────────────────────────────────────
  /// Mute
  /// ─────────────────────────────────────────────────────────

  Future<void> toggleMute() async {
    _isMuted = !_isMuted;
    isMuted.value = _isMuted;

    if (_isMuted) {
      // Volume change is non-blocking — no need to queue.
      try { _player.setVolume(0.0); } catch (_) {}
      return;
    }

    try { _player.setVolume(_targetVolume); } catch (_) {}

    // Unmuting while the player is idle: restart from scratch so
    // the user hears audio without having to swipe again.
    if (_currentProfileId != null && _currentMusic != null) {
      final state = _player.playerState;
      if (state.processingState == ProcessingState.idle ||
          !state.playing) {
        final profileId = _currentProfileId!;
        final music     = _currentMusic!;

        _playbackGeneration++;
        final generation = _playbackGeneration;

        _enqueue(() => _playProfileMusicInternal(
              profileId,
              music,
              generation: generation,
            ));
      }
    }
  }

  void setMuted(bool muted) {
    if (_isMuted == muted) return;
    _isMuted = muted;
    isMuted.value = muted;

    if (muted) {
      try { _player.setVolume(0.0); } catch (_) {}
      return;
    }

    try { _player.setVolume(_targetVolume); } catch (_) {}

    // If the source is already loaded and just paused, resume in-place.
    if (_currentProfileId != null && _currentMusic != null) {
      final state = _player.playerState;
      if (state.processingState == ProcessingState.ready &&
          !state.playing) {
        _player.play();
        _isPlaying = true;
        isPlaying.value = true;
      }
    }
  }

  /// ─────────────────────────────────────────────────────────
  /// Dispose
  /// ─────────────────────────────────────────────────────────

  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;

    _visibilityDebounce?.cancel();

    await _positionSubscription?.cancel();
    await _stateSubscription?.cancel();

    try {
      await _player.stop();
      await _player.dispose();
    } catch (_) {}

    isMuted.dispose();
    isPlaying.dispose();
  }

  /// ─────────────────────────────────────────────────────────
  /// Getters
  /// ─────────────────────────────────────────────────────────

  bool          get muted            => _isMuted;
  bool          get playing          => _isPlaying;
  String?       get currentProfileId => _currentProfileId;
  ProfileMusic? get currentMusic     => _currentMusic;
}