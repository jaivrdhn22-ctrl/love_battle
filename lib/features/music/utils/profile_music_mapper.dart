import 'package:flutter/foundation.dart';

import '../../profile/models/profile_model.dart';
import '../data/models/profile_music_model.dart' as music_model;

/// Converts an [AmityProfile] to a [music_model.ProfileMusic] for playback.
music_model.ProfileMusic? profileMusicFromAmity(AmityProfile profile) {
  final rawMusic = profile.music;
  if (rawMusic == null) {
    if (kDebugMode) {
      debugPrint(
        '[MusicTrace] profileMusicFromAmity null profileId=${profile.id} '
        'profile.music=null',
      );
    }
    return null;
  }

  try {
    final result = music_model.ProfileMusic(
      trackId: rawMusic.trackId,
      title: rawMusic.title,
      artist: rawMusic.artist,
      previewUrl: rawMusic.previewUrl,
      imageUrl: rawMusic.imageUrl ?? '',
      startMs: rawMusic.startMs ?? 0,
      durationMs: rawMusic.durationMs,
      addedAt: (rawMusic.addedAt ?? DateTime.now()).toIso8601String(),
    );
    if (kDebugMode) {
      debugPrint(
        '[MusicTrace] profileMusicFromAmity OK profileId=${profile.id} '
        'trackId=${result.trackId} startMs=${result.startMs} '
        'durationMs=${result.durationMs}',
      );
    }
    return result;
  } catch (e) {
    if (kDebugMode) {
      debugPrint(
        '[MusicTrace] profileMusicFromAmity FAILED profileId=${profile.id} '
        'profile.music=$rawMusic error=$e',
      );
    }
    return null;
  }
}
