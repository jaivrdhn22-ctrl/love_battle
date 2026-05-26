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

  String? _currentProfileId;
  ProfileMusic? _currentMusic;

  bool _isMuted = false;
  bool _isPlaying = false;
  bool _isDisposed = false;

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

    _visibilityDebounce = Timer(
      _visibilityDebounceDelay,
      () async {

        if (_isDisposed) return;

        if (music == null) {
          await stop();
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

    if (_isDisposed) return;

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
              "[Music] Cache miss → fetching ${music.trackId}");
        }

        musicPackage =
            await MusicApiService.prepareTrack(music.trackId);
      }

      if (musicPackage == null) return;

      final streamUrl = musicPackage.streamUrl;

      if (streamUrl.isEmpty) return;

      /// Configure player

      await _player.setLoopMode(LoopMode.off);
      
      // ── Set initial volume based on mute state ────────────────────────────────
      await _player.setVolume(_isMuted ? 0.0 : 1.0);

      await _player.setAudioSource(
        AudioSource.uri(Uri.parse(streamUrl)),
      );

      /// Segment playback - seek before play

      if (music.startMs > 0) {
        _segmentStartMs = music.startMs;
        _segmentEndMs = music.startMs + music.durationMs;

        await _player.seek(
          Duration(milliseconds: _segmentStartMs!),
        );
      } else {
        _segmentStartMs = null;
        _segmentEndMs = null;
      }

      await _player.play();

      isPlaying.value = true;

      if (kDebugMode) {
        debugPrint(
            "[Music] Playing profile=$profileId");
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

  Future<void> stopForSwipe() async {

    if (_isDisposed) return;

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

  /// ─────────────────────────────────────────────────────────
  /// Full stop
  /// ─────────────────────────────────────────────────────────

  Future<void> stop() => _stopInternal();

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

    // ── When unmuting: if player is idle or not playing, restart profile music ──
    if (_currentProfileId != null && _currentMusic != null) {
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

    // ── If unmuting and player has a source but is not playing, resume ──────────
    if (_currentProfileId != null && _currentMusic != null) {
      // Check if player has a source and is ready but not playing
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