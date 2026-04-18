import 'dart:async';
import 'package:just_audio/just_audio.dart';
import '../data/models/music_package_model.dart';

class TrimAudioController {
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<Duration>? _positionSubscription;
  int? _segmentStartMs;
  int? _segmentEndMs;
  bool _isLoopSeeking = false;
  MusicPackage? _package;

  Future<void> load(MusicPackage package) async {
    _package = package;

   await _player.setUrl(package.streamUrl);

   // 🔥 Ensure player is READY before any seek/play
   if (_player.processingState != ProcessingState.ready) {
    await _player.playerStateStream.firstWhere(
      (state) => state.processingState == ProcessingState.ready,
    );
  }
}

  Duration? get duration {
    if (_package == null) return null;
    return Duration(milliseconds: _package!.durationMs);
  }

  Future<void> playSegment({
    required int startMs,
    required int durationMs,
  }) async {
    // Cancel and nullify any existing subscription at the start
    await _positionSubscription?.cancel();
    _positionSubscription = null;

    // Store segment boundaries
    _segmentStartMs = startMs;
    _segmentEndMs = startMs + durationMs;

    // Wait for player to be ready BEFORE seeking
    if (_player.processingState != ProcessingState.ready) {
      await _player.playerStateStream.firstWhere(
        (state) => state.processingState == ProcessingState.ready,
      );
    }

    // After ready state is confirmed, perform seek and playback operations
    await _player.setLoopMode(LoopMode.off);
    await _player.setVolume(1.0);

    // 🔥 Start playing FIRST
    await _player.play();

    // 🔥 THEN force seek (this is the key fix)
    await _player.seek(Duration(milliseconds: startMs));

    

    // Attach position subscription AFTER calling play()
    _positionSubscription = _player.positionStream.listen((position) {
      if (_segmentStartMs == null || _segmentEndMs == null) return;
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
    });
  }

  Future<void> stop() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _segmentStartMs = null;
    _segmentEndMs = null;
    _isLoopSeeking = false;
    await _player.stop();
  }

  Future<void> dispose() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _segmentStartMs = null;
    _segmentEndMs = null;
    _isLoopSeeking = false;
    await _player.stop();
    await _player.dispose();
  }
}

