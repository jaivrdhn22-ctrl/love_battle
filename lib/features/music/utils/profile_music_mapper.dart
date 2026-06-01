import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../profile/models/profile_model.dart';
import '../data/models/profile_music_model.dart' as music_model;

/// Converts an [AmityProfile] to a [music_model.ProfileMusic] for playback/preload.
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
    final musicDataMap = Map<String, dynamic>.from(rawMusic.toMap());

    final addedAt = musicDataMap['addedAt'];
    if (addedAt is Timestamp) {
      musicDataMap['addedAt'] = addedAt.toDate().toIso8601String();
    } else if (addedAt is DateTime) {
      musicDataMap['addedAt'] = addedAt.toIso8601String();
    } else if (addedAt == null) {
      musicDataMap['addedAt'] = DateTime.now().toIso8601String();
    } else {
      musicDataMap['addedAt'] = addedAt.toString();
    }

    musicDataMap['imageUrl'] ??= '';
    musicDataMap['startMs'] ??= rawMusic.startMs ?? 0;
    musicDataMap['durationMs'] ??= rawMusic.durationMs ?? 15000;

    final result = music_model.ProfileMusic.fromMap(musicDataMap);
    if (kDebugMode) {
      debugPrint(
        '[MusicTrace] profileMusicFromAmity OK profileId=${profile.id} '
        'trackId=${result.trackId} prepareVideoId=${result.prepareVideoId} '
        'startMs=${result.startMs} durationMs=${result.durationMs}',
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
