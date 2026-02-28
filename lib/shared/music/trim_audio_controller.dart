import 'dart:async';
import 'package:just_audio/just_audio.dart';
import 'music_api_service.dart';

class TrimAudioController {
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<Duration>? _positionSubscription;
  int? _segmentStartMs;
  int? _segmentEndMs;

  Future<void> load(String trackId) async {
    final streamUrl = MusicApiService.streamUrl(trackId);
    if (streamUrl.isEmpty) return;

    await _player.setUrl(streamUrl);
  }

  Duration? get duration => _player.duration;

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
    await _player.seek(Duration(milliseconds: startMs));
    await _player.setLoopMode(LoopMode.off);
    await _player.play();

    // Attach position subscription AFTER calling play()
    _positionSubscription = _player.positionStream.listen((position) {
      if (_segmentStartMs == null || _segmentEndMs == null) return;

      final positionMs = position.inMilliseconds;

      // If position reaches or exceeds segment end, seek back to start
      if (positionMs >= _segmentEndMs!) {
        _player.seek(Duration(milliseconds: _segmentStartMs!));
      }
    });
  }

  Future<void> stop() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _segmentStartMs = null;
    _segmentEndMs = null;
    await _player.stop();
  }

  Future<void> dispose() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    await _player.stop();
    await _player.dispose();
  }
}

