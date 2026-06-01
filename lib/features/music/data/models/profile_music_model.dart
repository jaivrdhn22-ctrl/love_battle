import '../services/music_api_service.dart';

/// Production-ready immutable model for profile music data.
/// 
/// Represents a music track associated with a user profile.
/// All fields are immutable and null-safe.
/// 
/// Usage:
/// ```dart
/// final music = ProfileMusic.fromMap({
///   'trackId': 'track:abc123',
///   'title': 'Song Title',
///   'artist': 'Artist Name',
///   'previewUrl': 'https://...',
///   'imageUrl': 'https://...',
///   'startMs': 0,
///   'durationMs': 15000,
///   'addedAt': DateTime.now().toIso8601String(),
/// });
/// ```
class ProfileMusic {
  /// Track ID (e.g., 'track:abc123')
  final String trackId;
  
  /// Video ID for the track
  final String? videoId;
  
  /// Track title
  final String title;
  
  /// Artist name
  final String artist;
  
  /// Preview audio URL (30-second preview)
  final String previewUrl;
  
  /// Album/cover image URL
  final String imageUrl;
  
  /// Start position in milliseconds (0-30000)
  final int startMs;
  
  /// Duration in milliseconds (max 15000ms = 15 seconds)
  final int durationMs;
  
  /// ISO 8601 timestamp when track was added
  final String addedAt;

  /// Creates an immutable ProfileMusic instance.
  /// 
  /// [durationMs] is clamped to max 15000ms (15 seconds).
  /// [startMs] must be >= 0.
  ProfileMusic({
    required this.trackId,
    this.videoId,
    required this.title,
    required this.artist,
    required this.previewUrl,
    required this.imageUrl,
    this.startMs = 0,
    int? durationMs,
    required this.addedAt,
  }) : durationMs = (durationMs ?? 15000).clamp(0, 15000);

  /// YouTube video id used for VPS [MusicApiService.prepareTrack].
  ///
  /// Prefer explicit [videoId]; otherwise derive from [trackId] or [previewUrl].
  String get prepareVideoId {
    final explicit = videoId?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;

    final tid = trackId.trim();
    if (tid.startsWith('track:') && tid.length > 6) {
      return tid.substring(6);
    }

    final fromPreview = MusicApiService.extractVideoIdFromUrl(previewUrl);
    if (fromPreview.isNotEmpty) return fromPreview;

    return tid;
  }

  /// Creates ProfileMusic from Firestore/JSON map.
  /// 
  /// Handles null values gracefully with defaults.
  /// Returns null if required fields are missing.
  factory ProfileMusic.fromMap(Map<String, dynamic>? map) {
    if (map == null) {
      throw ArgumentError('ProfileMusic.fromMap: map cannot be null');
    }

    final trackId = map['trackId']?.toString();
    final videoId = map['videoId']?.toString();
    final title = map['title']?.toString();
    final artist = map['artist']?.toString();
    final previewUrl = map['previewUrl']?.toString();
    final imageUrl = map['imageUrl']?.toString();
    final addedAt = map['addedAt']?.toString();

    if (trackId == null || 
        title == null || 
        artist == null || 
        previewUrl == null || 
        imageUrl == null || 
        addedAt == null) {
      throw ArgumentError(
        'ProfileMusic.fromMap: Missing required fields. '
        'Required: trackId, title, artist, previewUrl, imageUrl, addedAt',
      );
    }

    return ProfileMusic(
      trackId: trackId,
      videoId: videoId,
      title: title,
      artist: artist,
      previewUrl: previewUrl,
      imageUrl: imageUrl,
      startMs: (map['startMs'] as num?)?.toInt() ?? 0,
      durationMs: (map['durationMs'] as num?)?.toInt(),
      addedAt: addedAt,
    );
  }

  /// Converts ProfileMusic to Firestore/JSON map.
  /// 
  /// All fields are included for complete serialization.
  Map<String, dynamic> toMap() {
    return {
      'trackId': trackId,
      'videoId': videoId,
      'title': title,
      'artist': artist,
      'previewUrl': previewUrl,
      'imageUrl': imageUrl,
      'startMs': startMs,
      'durationMs': durationMs,
      'addedAt': addedAt,
    };
  }

  /// Creates a copy with modified fields.
  /// 
  /// Only specified fields are changed; others remain the same.
  ProfileMusic copyWith({
    String? trackId,
    String? videoId,
    String? title,
    String? artist,
    String? previewUrl,
    String? imageUrl,
    int? startMs,
    int? durationMs,
    String? addedAt,
  }) {
    return ProfileMusic(
      trackId: trackId ?? this.trackId,
      videoId: videoId ?? this.videoId,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      previewUrl: previewUrl ?? this.previewUrl,
      imageUrl: imageUrl ?? this.imageUrl,
      startMs: startMs ?? this.startMs,
      durationMs: durationMs ?? this.durationMs,
      addedAt: addedAt ?? this.addedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ProfileMusic &&
        other.trackId == trackId &&
        other.videoId == videoId &&
        other.title == title &&
        other.artist == artist &&
        other.previewUrl == previewUrl &&
        other.imageUrl == imageUrl &&
        other.startMs == startMs &&
        other.durationMs == durationMs &&
        other.addedAt == addedAt;
  }

  @override
  int get hashCode {
    return Object.hash(
      trackId,
      videoId,
      title,
      artist,
      previewUrl,
      imageUrl,
      startMs,
      durationMs,
      addedAt,
    );
  }

  @override
  String toString() {
    return 'ProfileMusic(trackId: $trackId, title: $title, artist: $artist, '
        'startMs: $startMs, durationMs: $durationMs)';
  }
}

