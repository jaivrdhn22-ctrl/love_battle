import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import '../data/models/profile_music_model.dart';
import '../data/services/music_api_service.dart';

/// Production-perfect global audio controller for AMOR dating app.
/// 
/// Apple-level smooth audio engine with zero UI lag, zero swipe disturbance.
/// Single global AudioPlayer instance reused for entire app lifecycle.
/// 
/// Architecture:
/// - Singleton pattern (one instance globally)
/// - Single AudioPlayer created once in constructor
/// - Listeners attached once during initialization
/// - PositionStream-based looping (no timers)
/// - Debounced profile visibility entry point
/// - Fade-in system (3 seconds)
/// - Zero rebuild triggers (ValueNotifier only)
/// - Memory leak prevention
/// 
/// Usage:
/// ```dart
/// final controller = GlobalAudioController();
/// 
/// // Profile becomes visible (debounced)
/// await controller.onProfileVisible('profile123', music);
/// 
/// // Toggle mute
/// controller.toggleMute();
/// 
/// // Stop for swipe
/// await controller.stopForSwipe();
/// 
/// // Full stop
/// await controller.stop();
/// ```
class GlobalAudioController {
  // Singleton pattern
  static final GlobalAudioController _instance = GlobalAudioController._internal();
  factory GlobalAudioController() => _instance;
  
  // Single global AudioPlayer instance (created once)
  late final AudioPlayer _player;
  
  // Current state
  String? _currentProfileId;
  ProfileMusic? _currentMusic;
  bool _isMuted = false;
  bool _isPlaying = false;
  bool _isDisposed = false;

  // Fade-in state
  Timer? _fadeTimer;
  static const double _targetVolume = 0.6;
  static const Duration _fadeDuration = Duration(seconds: 3);
  static const int _fadeSteps = 30;

  // Segment loop state (positionStream-based only)
  int? _segmentStartMs;
  int? _segmentEndMs;
  bool _isLoopSeeking = false;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<PlayerState>? _stateSubscription;

  // Profile visibility debounce
  Timer? _visibilityDebounce;
  static const Duration _visibilityDebounceDelay = Duration(milliseconds: 120);

  // Public notifiers (no setState, no rebuilds)
  final ValueNotifier<bool> isMuted = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isPlaying = ValueNotifier<bool>(false);

  /// Private constructor - creates single AudioPlayer instance.
  GlobalAudioController._internal() {
    _player = AudioPlayer();
    _attachListeners();
  }

  /// Attaches listeners once during initialization.
  /// 
  /// Never called again. Listeners persist for app lifecycle.
  void _attachListeners() {
    // Position stream for segment looping
    _positionSubscription = _player.positionStream.listen((position) {
      _handlePositionUpdate(position);
    });

    // Player state stream for isPlaying updates
    _stateSubscription = _player.playerStateStream.listen((state) {
      final wasPlaying = _isPlaying;
      _isPlaying = state.processingState == ProcessingState.ready &&
                   state.playing;
      
      if (wasPlaying != _isPlaying) {
        isPlaying.value = _isPlaying;
      }
    });
  }

  /// Handles position updates for segment looping.
  /// 
  /// Loops segment when position >= segmentEnd.
  /// No timers - pure positionStream-based.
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
          .whenComplete(() {
            _isLoopSeeking = false;
          });
    }
  }

  /// Profile visibility entry point with debounce protection.
  /// 
  /// Called when discover card becomes visible.
  /// Debounces rapid profile changes (only last visible plays).
  /// 
  /// [profileId] - Unique profile identifier
  /// [music] - ProfileMusic model (null = stop)
  Future<void> onProfileVisible(String profileId, ProfileMusic? music) async {
    if (_isDisposed) return;

    // Cancel previous debounce
    _visibilityDebounce?.cancel();

    // Debounce with delay
    _visibilityDebounce = Timer(_visibilityDebounceDelay, () async {
      if (_isDisposed) return;

      // If music is null, stop
      if (music == null) {
        await stop();
        return;
      }

      // If muted, do nothing
      if (_isMuted) {
        return;
      }

      // If same profile already playing, do nothing
      if (_currentProfileId == profileId && 
          _isPlaying &&
          _currentMusic?.trackId == music.trackId) {
        return;
      }

      // Play new profile music
      await playProfileMusic(profileId, music);
    });
  }

  /// Plays music for a profile.
  /// 
  /// Reuses same AudioPlayer instance.
  /// Stops previous audio first.
  /// Sets up fade-in and segment looping.
  /// 
  /// [profileId] - Unique profile identifier
  /// [music] - ProfileMusic model with track details
  Future<void> playProfileMusic(String profileId, ProfileMusic music) async {
    if (_isDisposed) return;

    // Stop previous audio first
    await _stopInternal();

    try {
      // Update state
      _currentProfileId = profileId;
      _currentMusic = music;

      // Prepare track package and get static stream URL
      final musicPackage = await MusicApiService.prepareTrack(music.trackId);
      if (musicPackage == null) {
        return;
      }

      final streamUrl = musicPackage.streamUrl;
      
      // Validate stream URL
      if (streamUrl.isEmpty) {
        if (kDebugMode) {
          debugPrint('GlobalAudioController: Empty stream URL, skipping playback');
        }
        return;
      }

      // Configure player (reuse same instance)
      await _player.setLoopMode(LoopMode.off); // We handle looping manually
      await _player.setVolume(0.0); // Start muted for fade-in
      
      // Load and play audio from VPS stream
      await _player.setUrl(streamUrl);
      _player.play(); // Do NOT await - fire and forget

      isPlaying.value = true;

      // Start fade-in
      _startFadeIn();

      // Setup segment loop (if segment is specified)
      // Check if segment is specified (startMs > 0 indicates custom segment)
      if (music.startMs > 0 || music.durationMs < 30000) {
        _segmentStartMs = music.startMs;
        _segmentEndMs = music.startMs + music.durationMs;
        
        // Seek to segment start
        await _player.seek(Duration(milliseconds: _segmentStartMs!));
      } else {
        _segmentStartMs = null;
        _segmentEndMs = null;
      }

      if (kDebugMode) {
        debugPrint('GlobalAudioController: Playing music for profile $profileId');
      }
    } catch (e) {
      // Silent error handling - never crash app
      // If stream fails, stop safely
      _isPlaying = false;
      isPlaying.value = false;
      await _stopInternal();
      
      if (kDebugMode) {
        debugPrint('GlobalAudioController: Error playing music from VPS: $e');
      }
    }
  }

  /// Starts fade-in animation over 3 seconds.
  /// 
  /// Gradually increases volume from 0.0 to target volume.
  /// Respects mute state.
  void _startFadeIn() {
    _fadeTimer?.cancel();

    final stepDuration = Duration(
      milliseconds: _fadeDuration.inMilliseconds ~/ _fadeSteps,
    );

    final volumeStep = _targetVolume / _fadeSteps;
    double currentVolume = 0.0;
    int step = 0;

    _fadeTimer = Timer.periodic(stepDuration, (timer) {
      // Stop if disposed
      if (_isDisposed) {
        timer.cancel();
        return;
      }

      // Stop if player is not actually playing
      if (!_player.playing) {
        timer.cancel();
        return;
      }

      // Stop when finished
      if (step >= _fadeSteps) {
        timer.cancel();
        return;
      }

      step++;
      currentVolume = (step * volumeStep).clamp(0.0, _targetVolume);

      _player.setVolume(_isMuted ? 0.0 : currentVolume);
    });
  }

  /// Stops audio immediately when card is dismissed (swipe).
  /// 
  /// Stops player, cancels fade timer, resets state.
  /// Does NOT dispose player (reused for next profile).
  Future<void> stopForSwipe() async {
    if (_isDisposed) return;

    // Cancel fade timer
    _fadeTimer?.cancel();
    _fadeTimer = null;

    // Stop player (do not dispose)
    try {
      await _player.stop();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('GlobalAudioController: Error stopping for swipe: $e');
      }
    }

    // Reset state
    _isPlaying = false;
    isPlaying.value = false;
    _segmentStartMs = null;
    _segmentEndMs = null;
    _isLoopSeeking = false;
    _currentProfileId = null;
    _currentMusic = null;
  }

  /// Stops audio playback and cleans up resources.
  /// 
  /// Cancels all timers and stops player.
  /// Resets all state.
  /// Does NOT dispose player (reused for app lifecycle).
  Future<void> stop() async {
    await _stopInternal();
  }

  /// Internal stop method with full cleanup.
  Future<void> _stopInternal() async {
    // Cancel timers
    _fadeTimer?.cancel();
    _fadeTimer = null;
    _visibilityDebounce?.cancel();
    _visibilityDebounce = null;

    // Stop main player (do not dispose)
    try {
      await _player.stop();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('GlobalAudioController: Error stopping player: $e');
      }
    }

    // Reset main player state
    _isPlaying = false;
    isPlaying.value = false;
    _segmentStartMs = null;
    _segmentEndMs = null;
    _isLoopSeeking = false;
    _currentProfileId = null;
    _currentMusic = null;
  }

  /// Toggles mute state.
  /// 
  /// Instantly updates volume on active player.
  /// Updates ValueNotifier for reactive UI updates.
  void toggleMute() {
    _isMuted = !_isMuted;
    isMuted.value = _isMuted;

    // Instantly update volume if player exists
    if (_isPlaying) {
      _player.setVolume(_isMuted ? 0.0 : _targetVolume);
    }

    if (kDebugMode) {
      debugPrint('GlobalAudioController: Mute toggled to $_isMuted');
    }
  }

  /// Sets mute state explicitly.
  /// 
  /// [muted] - True to mute, false to unmute
  void setMuted(bool muted) {
    if (_isMuted == muted) return;
    _isMuted = muted;
    isMuted.value = _isMuted;

    if (_isPlaying) {
      _player.setVolume(_isMuted ? 0.0 : _targetVolume);
    }
  }

  /// Disposes all resources.
  /// 
  /// Call this when app closes (optional - singleton persists).
  /// Prevents memory leaks.
  Future<void> dispose() async {
    if (_isDisposed) return;
    
    _isDisposed = true;
    
    // Cancel all timers
    _fadeTimer?.cancel();
    _fadeTimer = null;
    _visibilityDebounce?.cancel();
    _visibilityDebounce = null;

    // Cancel main player subscriptions
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    await _stateSubscription?.cancel();
    _stateSubscription = null;

    // Stop and dispose main player
    try {
      await _player.stop();
      await _player.dispose();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('GlobalAudioController: Error disposing player: $e');
      }
    }

    // Reset state
    _isPlaying = false;
    isPlaying.value = false;
    _segmentStartMs = null;
    _segmentEndMs = null;
    _isLoopSeeking = false;
    _currentProfileId = null;
    _currentMusic = null;
    
    // Dispose notifiers
    isMuted.dispose();
    isPlaying.dispose();
    
    if (kDebugMode) {
      debugPrint('GlobalAudioController: Disposed');
    }
  }

  // Getters for current state
  bool get muted => _isMuted;
  bool get playing => _isPlaying;
  String? get currentProfileId => _currentProfileId;
  ProfileMusic? get currentMusic => _currentMusic;
}

