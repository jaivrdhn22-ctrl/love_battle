// lib/features/music/controllers/global_audio_controller.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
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

  String? _currentProfileId;
  ProfileMusic? _currentMusic;

  bool _isMuted = false;
  bool _isPlaying = false;
  bool _isDisposed = false;

  /// Playback gate — both must be true for [onProfileVisible] to start audio.
  bool _discoverTabActive = false;
  bool _appPlaybackAllowed = true;

  bool get _canPlay =>
      !_isDisposed && _discoverTabActive && _appPlaybackAllowed;

  /// ─────────────────────────────────────────────────────────
  /// Fade-in
  /// ─────────────────────────────────────────────────────────

  static const double _targetVolume = 1.0;

  /// ─────────────────────────────────────────────────────────
  /// Segment looping
  /// ─────────────────────────────────────────────────────────

  int? _segmentStartMs;
  int? _segmentEndMs;

  bool _isLoopSeeking = false;

  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<PlayerState>? _stateSubscription;

  /// ─────────────────────────────────────────────────────────
  /// Debounce
  /// ─────────────────────────────────────────────────────────

  Timer? _visibilityDebounce;

  static const Duration _visibilityDebounceDelay =
      Duration(milliseconds: 40);

  /// ─────────────────────────────────────────────────────────
  /// UI notifiers
  /// ─────────────────────────────────────────────────────────

  final ValueNotifier<bool> isMuted = ValueNotifier(false);
  final ValueNotifier<bool> isPlaying = ValueNotifier(false);

  /// ─────────────────────────────────────────────────────────
  /// Player listeners
  /// ─────────────────────────────────────────────────────────

  void _attachListeners() {

    _positionSubscription = _player.positionStream.listen(
      _handlePositionUpdate,
    );

    _stateSubscription = _player.playerStateStream.listen((state) {

      final wasPlaying = _isPlaying;

      _isPlaying =
          state.processingState == ProcessingState.ready &&
          state.playing;

      if (wasPlaying != _isPlaying) {
        isPlaying.value = _isPlaying;
      }
    });
  }

  /// ─────────────────────────────────────────────────────────
  /// Segment loop handler
  /// ─────────────────────────────────────────────────────────

  void _handlePositionUpdate(Duration position) {

    if (_segmentStartMs == null || _segmentEndMs == null) return;
    if (_isDisposed || !_isPlaying) return;
    if (_isLoopSeeking) return;

    final positionMs = position.inMilliseconds;

    if (positionMs >= (_segmentEndMs! - 50)) {

      _isLoopSeeking = true;

      _player
          .seek(Duration(milliseconds: _segmentStartMs!))
          .catchError((_) {})
          .whenComplete(() => _isLoopSeeking = false);
    }
  }

  /// ─────────────────────────────────────────────────────────
  /// Playback gate (orchestrated by MainTabsScreen)
  /// ─────────────────────────────────────────────────────────

  void setDiscoverTabActive(bool active) {
    if (kDebugMode) {
      debugPrint(
        '[MusicTrace] setDiscoverTabActive($active) '
        'was=$_discoverTabActive _canPlay=$_canPlay',
      );
    }
    if (_discoverTabActive == active) return;
    _discoverTabActive = active;

    if (!active) {
      unawaited(_haltPlayback());
    }
  }

  void onAppLifecycleState(AppLifecycleState state) {
    if (kDebugMode) {
      debugPrint(
        '[MusicTrace] onAppLifecycleState($state) '
        'discoverTabActive=$_discoverTabActive '
        'appPlaybackAllowed=$_appPlaybackAllowed _canPlay=$_canPlay',
      );
    }
    switch (state) {
      case AppLifecycleState.resumed:
        _appPlaybackAllowed = true;
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _appPlaybackAllowed = false;
        unawaited(_haltPlayback());
        break;
    }
    if (kDebugMode) {
      debugPrint(
        '[MusicTrace] onAppLifecycleState after '
        'appPlaybackAllowed=$_appPlaybackAllowed _canPlay=$_canPlay',
      );
    }
  }

  /// ─────────────────────────────────────────────────────────
  /// Discover entry
  /// ─────────────────────────────────────────────────────────

  Future<void> onProfileVisible(
    String profileId,
    ProfileMusic? music, {
    List<ProfileMusic> allProfiles = const [],
    int currentIndex = 0,
  }) async {

    if (_isDisposed) return;

    _visibilityDebounce?.cancel();

    if (kDebugMode) {
      debugPrint(
        '[MusicTrace] onProfileVisible profileId=$profileId '
        'music=$music discoverTabActive=$_discoverTabActive '
        'appPlaybackAllowed=$_appPlaybackAllowed _canPlay=$_canPlay',
      );
    }

    if (!_canPlay) {
      if (kDebugMode) {
        debugPrint(
          '[MusicTrace] onProfileVisible BLOCKED by _canPlay '
          '(discoverTabActive=$_discoverTabActive '
          'appPlaybackAllowed=$_appPlaybackAllowed)',
        );
      }
      return;
    }

    _visibilityDebounce = Timer(
      _visibilityDebounceDelay,
      () async {

        if (_isDisposed || !_canPlay) {
          if (kDebugMode) {
            debugPrint(
              '[MusicTrace] onProfileVisible debounce BLOCKED '
              '_canPlay=$_canPlay discoverTabActive=$_discoverTabActive '
              'appPlaybackAllowed=$_appPlaybackAllowed',
            );
          }
          return;
        }

        if (music == null) {
          if (kDebugMode) {
            debugPrint('[MusicTrace] onProfileVisible music=null → halt');
          }
          await _haltPlayback();
          return;
        }

        // ── CRITICAL: Never exit early due to mute state ────────────────────────
        // Audio must ALWAYS load and play internally, even when muted.
        // Muting only controls volume (setVolume(0)), not playback state.

        if (_currentProfileId == profileId &&
            _isPlaying &&
            _currentMusic?.trackId == music.trackId) {
          return;
        }

        await playProfileMusic(
          profileId,
          music,
          allProfiles: allProfiles,
          currentIndex: currentIndex,
        );
      },
    );
  }

  /// ─────────────────────────────────────────────────────────
  /// Core playback
  /// ─────────────────────────────────────────────────────────

  Future<void> playProfileMusic(
    String profileId,
    ProfileMusic music, {
    List<ProfileMusic> allProfiles = const [],
    int currentIndex = 0,
  }) async {

    if (kDebugMode) {
      debugPrint(
        '[MusicTrace] playProfileMusic profileId=$profileId '
        'trackId=${music.trackId} videoId=${music.videoId} '
        'startMs=${music.startMs} durationMs=${music.durationMs} '
        '_canPlay=$_canPlay discoverTabActive=$_discoverTabActive '
        'appPlaybackAllowed=$_appPlaybackAllowed',
      );
    }

    if (_isDisposed || !_canPlay) {
      if (kDebugMode) {
        debugPrint(
          '[MusicTrace] playProfileMusic BLOCKED at entry '
          '_canPlay=$_canPlay',
        );
      }
      return;
    }

    await _stopInternal();

    try {

      _currentProfileId = profileId;
      _currentMusic = music;

      /// Seed preload pipeline

      if (allProfiles.isNotEmpty) {
        unawaited(
          AudioPreloadManager.instance
              .preloadProfiles(allProfiles, currentIndex),
        );
      }

      /// Cache-first lookup

      var musicPackage =
          await AudioPreloadManager.instance.getCachedTrack(
        music.trackId,
      );

      if (musicPackage == null) {

        if (kDebugMode) {
          debugPrint(
              "[MusicTrace] Cache miss → prepareTrack(${music.trackId})");
        }

        musicPackage =
            await MusicApiService.prepareTrack(music.trackId);
        if (kDebugMode) {
          debugPrint(
            '[MusicTrace] prepareTrack response=$musicPackage',
          );
        }
      }

      if (musicPackage == null) {
        if (kDebugMode) {
          debugPrint('[MusicTrace] playProfileMusic STOP: musicPackage=null');
        }
        return;
      }

      final streamUrl = musicPackage.streamUrl;

      if (streamUrl.isEmpty) {
        if (kDebugMode) {
          debugPrint('[MusicTrace] playProfileMusic STOP: streamUrl empty');
        }
        return;
      }

      if (!_canPlay) {
        if (kDebugMode) {
          debugPrint(
            '[MusicTrace] playProfileMusic STOP after prepare: _canPlay=false '
            'discoverTabActive=$_discoverTabActive '
            'appPlaybackAllowed=$_appPlaybackAllowed',
          );
        }
        return;
      }

      if (kDebugMode) {
        debugPrint('[MusicTrace] setAudioSource url=$streamUrl');
      }

      /// Configure player

      await _player.setLoopMode(LoopMode.off);
      
      // ── Set initial volume based on mute state ────────────────────────────────
      await _player.setVolume(_isMuted ? 0.0 : 1.0);

      await _player.setAudioSource(
        AudioSource.uri(Uri.parse(streamUrl)),
      );

      if (kDebugMode) {
        final state = _player.playerState;
        debugPrint(
          '[MusicTrace] after setAudioSource '
          'processingState=${state.processingState} '
          'playing=${state.playing} duration=${_player.duration}',
        );
      }

      /// Segment playback - seek before play

      if (music.startMs > 0) {
        _segmentStartMs = music.startMs;
        _segmentEndMs = music.startMs + music.durationMs;

        if (kDebugMode) {
          debugPrint(
            '[MusicTrace] seek before play → ${music.startMs}ms '
            'segmentEnd=$_segmentEndMs',
          );
        }
        await _player.seek(
          Duration(milliseconds: _segmentStartMs!),
        );
      } else {
        _segmentStartMs = null;
        _segmentEndMs = null;
      }

      if (kDebugMode) {
        debugPrint(
          '[MusicTrace] play() position=${_player.position} '
          'processingState=${_player.playerState.processingState}',
        );
      }
      await _player.play();

      isPlaying.value = true;

      if (kDebugMode) {
        final state = _player.playerState;
        debugPrint(
          '[MusicTrace] playProfileMusic SUCCESS profile=$profileId '
          'playing=${state.playing} '
          'processingState=${state.processingState} '
          'position=${_player.position} duration=${_player.duration}',
        );
      }

    } catch (e) {

      _isPlaying = false;
      isPlaying.value = false;

      await _stopInternal();

      if (kDebugMode) {
        debugPrint("[Music] Playback error → $e");
      }
    }
  }

  /// ─────────────────────────────────────────────────────────
  /// Fade-in
  /// ─────────────────────────────────────────────────────────

  /// ─────────────────────────────────────────────────────────
  /// Stop for swipe
  /// ─────────────────────────────────────────────────────────

  Future<void> stopForSwipe() => _haltPlayback();

  /// ─────────────────────────────────────────────────────────
  /// Full stop
  /// ─────────────────────────────────────────────────────────

  Future<void> stop() => _haltPlayback();

  Future<void> _haltPlayback() async {
    if (_isDisposed) return;

    _visibilityDebounce?.cancel();

    try {
      await _player.stop();
    } catch (_) {}

    _isPlaying = false;
    isPlaying.value = false;

    _segmentStartMs = null;
    _segmentEndMs = null;

    _currentProfileId = null;
    _currentMusic = null;
  }

  Future<void> _stopInternal() async {
    _visibilityDebounce?.cancel();

    try {
      await _player.pause();
      await _player.seek(Duration.zero);
    } catch (_) {}

    _isPlaying = false;
    isPlaying.value = false;

    _segmentStartMs = null;
    _segmentEndMs = null;

    _currentProfileId = null;
    _currentMusic = null;
  }

  /// ─────────────────────────────────────────────────────────
  /// Mute
  /// ─────────────────────────────────────────────────────────

  Future<void> toggleMute() async {

    _isMuted = !_isMuted;
    isMuted.value = _isMuted;

    // ── If muting, always set volume to 0 immediately ────────────────────────────
    if (_isMuted) {
      _player.setVolume(0.0);
      return;
    }

    // ── If unmuting ─────────────────────────────────────────────────────────────
    _player.setVolume(_targetVolume);

    // ── When unmuting: restart only if playback gate allows ──
    if (_canPlay && _currentProfileId != null && _currentMusic != null) {
      final state = _player.playerState;
      if (state.processingState == ProcessingState.idle || !state.playing) {
        try {
          await playProfileMusic(_currentProfileId!, _currentMusic!);
        } catch (e) {
          if (kDebugMode) {
            debugPrint("Failed to resume profile music: $e");
          }
        }
      }
    }
  }

  void setMuted(bool muted) {

    if (_isMuted == muted) return;

    _isMuted = muted;
    isMuted.value = muted;

    // ── If muting, always set volume to 0 immediately ────────────────────────────
    if (muted) {
      _player.setVolume(0.0);
      return;
    }

    // ── If unmuting ─────────────────────────────────────────────────────────────
    _player.setVolume(_targetVolume);

    // ── If unmuting and gate allows, resume when ready ──────────
    if (_canPlay && _currentProfileId != null && _currentMusic != null) {
      final state = _player.playerState;
      if (state.processingState == ProcessingState.ready && !state.playing) {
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

    await _player.stop();
    await _player.dispose();

    isMuted.dispose();
    isPlaying.dispose();
  }

  /// ─────────────────────────────────────────────────────────
  /// Getters
  /// ─────────────────────────────────────────────────────────

  bool get muted => _isMuted;
  bool get playing => _isPlaying;

  String? get currentProfileId => _currentProfileId;
  ProfileMusic? get currentMusic => _currentMusic;
}