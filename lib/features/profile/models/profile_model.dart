import 'package:cloud_firestore/cloud_firestore.dart';
import 'profile_prompt_model.dart';

/// Profile music data model for user profiles
class ProfileMusic {
  const ProfileMusic({
    required this.trackId,
    required this.title,
    required this.artist,
    required this.previewUrl,
    this.imageUrl,
    this.startMs,
    this.durationMs,
    this.addedAt,
  });

  final String trackId;
  final String title;
  final String artist;
  final String previewUrl;
  final String? imageUrl;
  final int? startMs;
  final int? durationMs;
  final DateTime? addedAt;

  /// Create ProfileMusic from Firestore map
  /// Returns null if map is null or invalid
  static ProfileMusic? fromMap(Map<String, dynamic>? map) {
    if (map == null) return null;
    
    final trackId = map['trackId']?.toString();
    final title = map['title']?.toString();
    final artist = map['artist']?.toString();
    final previewUrl = map['previewUrl']?.toString();
    
    // Return null if required fields are missing
    if (trackId == null || trackId.isEmpty ||
        title == null || title.isEmpty) {
      return null;
    }
    
    return ProfileMusic(
      trackId: trackId,
      title: title,
      artist: artist ?? '',
      previewUrl: previewUrl ?? '',
      imageUrl: map['imageUrl']?.toString(),
      startMs: map['startMs'] is int ? map['startMs'] : (map['startMs'] != null ? int.tryParse(map['startMs'].toString()) : null),
      durationMs: map['durationMs'] is int ? map['durationMs'] : (map['durationMs'] != null ? int.tryParse(map['durationMs'].toString()) : null),
      addedAt: map['addedAt'] != null 
          ? (map['addedAt'] is DateTime 
              ? map['addedAt'] 
              : (map['addedAt'] is Timestamp 
                  ? (map['addedAt'] as Timestamp).toDate() 
                  : null))
          : null,
    );
  }

  /// Convert ProfileMusic to Firestore map
  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'trackId': trackId,
      'title': title,
      'artist': artist,
      'previewUrl': previewUrl,
    };
    
    if (imageUrl != null) map['imageUrl'] = imageUrl;
    if (startMs != null) map['startMs'] = startMs;
    if (durationMs != null) map['durationMs'] = durationMs;
    if (addedAt != null) {
      map['addedAt'] = Timestamp.fromDate(addedAt!);
    }
    
    return map;
  }

  ProfileMusic copyWith({
    String? trackId,
    String? title,
    String? artist,
    String? previewUrl,
    String? imageUrl,
    int? startMs,
    int? durationMs,
    DateTime? addedAt,
  }) {
    return ProfileMusic(
      trackId: trackId ?? this.trackId,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      previewUrl: previewUrl ?? this.previewUrl,
      imageUrl: imageUrl ?? this.imageUrl,
      startMs: startMs ?? this.startMs,
      durationMs: durationMs ?? this.durationMs,
      addedAt: addedAt ?? this.addedAt,
    );
  }
}

class AmityProfile {
  const AmityProfile({
    required this.id,
    required this.uid,
    required this.name,
    required this.branch,
    required this.year,
    required this.imageUrl,
    required this.bio,
    this.photoUrls = const [],
    this.interests = const [],
    this.isRecommended = false,
    this.isSelf = false,
    this.music,
    this.prompts = const [],
    this.personalityTraits = const [],
  });

  final String id;
  final String uid;
  final String name;
  final String branch;
  final String year;
  /// Legacy single photo field used across the existing Phase‑1 UI.
  ///
  /// Newer screens should prefer [photoUrls]/[photos]/[primaryPhotoUrl].
  final String imageUrl;
  /// Multi-photo support for Phase‑1 (in-memory URLs only).
  final List<String> photoUrls;
  final String bio;
  final List<String> interests;
  final bool isRecommended;
  final bool isSelf;
  /// Profile music data for autoplay feature
  final ProfileMusic? music;
  /// User-selected prompts and answers
  final List<ProfilePrompt> prompts;
  /// Derived personality traits from soulmateData
  final List<String> personalityTraits;

  /// Validates if a URL string is a valid photo URL
  /// Returns true only if:
  /// - Not empty after trim
  /// - Not "null" string
  /// - Starts with http:// or https://
  /// - Has minimum length (at least "https://a" = 10 chars)
  static bool _isValidPhotoUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;
    if (trimmed.toLowerCase() == 'null') return false;
    if (trimmed.length < 10) return false; // Minimum valid URL length
    return trimmed.startsWith('http://') || trimmed.startsWith('https://');
  }

  /// Single source of truth for valid photos
  /// Returns ONLY non-empty, valid, unique photo URLs
  /// Filters out empty strings, "null" strings, invalid URLs, and duplicates
  List<String> get validPhotos {
    final allUrls = <String>[
      ...photoUrls,
      if (imageUrl.isNotEmpty) imageUrl,
    ];
    
    // Trim, validate, and deduplicate using Set
    final seen = <String>{};
    final result = <String>[];
    
    for (final url in allUrls) {
      final trimmed = url.trim();
      if (_isValidPhotoUrl(trimmed) && seen.add(trimmed)) {
        result.add(trimmed);
      }
    }
    
    return result;
  }

  /// Number of valid photos (computed, not stored)
  int get validPhotoCount => validPhotos.length;

  /// Legacy getter for backward compatibility
  /// Returns validPhotos (filtered list)
  @Deprecated('Use validPhotos instead')
  List<String> get photos => validPhotos;

  /// Primary photo URL - returns empty string if no valid photos exist
  String get primaryPhotoUrl => validPhotos.isEmpty ? '' : validPhotos.first;

  /// Create AmityProfile from Firestore map
  factory AmityProfile.fromMap(String id, Map<String, dynamic> map) {
    /// SAFE PHOTO PARSE (Supports photos, photoUrls, and single photoUrl)
    final List<String> resolvedPhotos = (() {
      final rawPhotos = map['photos'];
      if (rawPhotos is List) {
        return rawPhotos
            .map((e) => e?.toString() ?? '')
            .where((e) => e.isNotEmpty)
            .toList();
      }

      final rawPhotoUrls = map['photoUrls'];
      if (rawPhotoUrls is List) {
        return rawPhotoUrls
            .map((e) => e?.toString() ?? '')
            .where((e) => e.isNotEmpty)
            .toList();
      }

      final single = map['photoUrl']?.toString() ?? map['profilePhotoUrl']?.toString();
      if (single != null && single.isNotEmpty) {
        return [single];
      }

      return <String>[];
    })();

    return AmityProfile(
      id: id,
      uid: map['uid']?.toString() ?? id,
      name: map['name']?.toString() ?? 'User',
      branch: map['branch']?.toString() ?? '',
      year: map['year']?.toString() ?? '',
      imageUrl: resolvedPhotos.isNotEmpty ? resolvedPhotos.first : '',
      bio: map['bio']?.toString() ?? '',
      photoUrls: resolvedPhotos,
      interests: (map['interests'] as List?)
              ?.map((e) => e?.toString() ?? '')
              .toList() ??
          [],
      isRecommended: map['isRecommended'] == true,
      isSelf: false,

      /// PROMPTS PARSE (safe null handling)
      prompts: (map['prompts'] as List?)
              ?.map((e) => ProfilePrompt.fromMap(Map<String, dynamic>.from(e)))
              .toList() ??
          [],

      /// PERSONALITY PARSE
      personalityTraits: _parsePersonalityTraits(map['soulmateData']),

      /// MUSIC PARSE (safe null handling with try-catch)
      music: () {
        ProfileMusic? parsedMusic;

        if (map['music'] != null && map['music'] is Map) {
          try {
            parsedMusic = ProfileMusic.fromMap(
              Map<String, dynamic>.from(map['music']),
            );
          } catch (_) {
            parsedMusic = null;
          }
        } else if (map['profileMusic'] != null && map['profileMusic'] is Map) {
          try {
            parsedMusic = ProfileMusic.fromMap(
              Map<String, dynamic>.from(map['profileMusic']),
            );
          } catch (_) {
            parsedMusic = null;
          }
        }

        return parsedMusic;
      }(),
    );
  }

  static List<String> _parsePersonalityTraits(dynamic soulmateData) {
    if (soulmateData is! Map) return [];
    final answers = soulmateData['answers'];
    if (answers is! Map) return [];

    final traits = <String>[];
    final questionOrder = ['q1', 'q2', 'q3', 'q4', 'q5', 'q6', 'q7', 'q8', 'q9', 'q10', 'q11', 'q12'];
    
    for (final qId in questionOrder) {
      if (traits.length >= 5) break;
      if (!answers.containsKey(qId)) continue;
      
      final answer = answers[qId];
      if (answer == null) continue;
      
      final val = int.tryParse(answer.toString());
      if (val == null) continue;

      String? trait;
      switch (qId) {
        case 'q1': trait = val == 0 ? 'Loves cozy time' : 'Adventure seeker'; break;
        case 'q2': trait = val == 0 ? 'Coffee date person' : 'Fun activity date'; break;
        case 'q3': trait = val == 0 ? 'Emotionally deep' : 'Spontaneous energy'; break;
        case 'q4': trait = val == 0 ? 'Texts all day' : 'Call over text'; break;
        case 'q5': trait = val == 0 ? 'Talks things out' : 'Needs space first'; break;
        case 'q6': trait = val == 0 ? 'Morning person' : 'Night owl'; break;
        case 'q7': trait = val == 0 ? 'Passionate lover' : 'Calm & steady'; break;
        case 'q8': trait = val == 0 ? 'Team decision maker' : 'Trusts intuition'; break;
        case 'q9': trait = val == 0 ? 'One-on-one person' : 'Social butterfly'; break;
        case 'q10': trait = val == 0 ? 'Expresses with words' : 'Shows through actions'; break;
        case 'q11': trait = val == 0 ? 'Planner' : 'Go with flow'; break;
        case 'q12': trait = val == 0 ? 'Ambitious & driven' : 'Balance focused'; break;
      }
      if (trait != null) traits.add(trait);
    }
    return traits;
  }

  AmityProfile copyWith({
    String? uid,
    String? name,
    String? branch,
    String? year,
    String? imageUrl,
    List<String>? photoUrls,
    String? bio,
    List<String>? interests,
    bool? isRecommended,
    bool? isSelf,
    ProfileMusic? music,
    List<ProfilePrompt>? prompts,
    List<String>? personalityTraits,
  }) {
    return AmityProfile(
      id: id,
      uid: uid ?? this.uid,
      name: name ?? this.name,
      branch: branch ?? this.branch,
      year: year ?? this.year,
      imageUrl: imageUrl ?? this.imageUrl,
      photoUrls: photoUrls ?? this.photoUrls,
      bio: bio ?? this.bio,
      interests: interests ?? this.interests,
      isRecommended: isRecommended ?? this.isRecommended,
      isSelf: isSelf ?? this.isSelf,
      music: music ?? this.music,
      prompts: prompts ?? this.prompts,
      personalityTraits: personalityTraits ?? this.personalityTraits,
    );
  }
}
