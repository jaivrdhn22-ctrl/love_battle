class AmityProfile {
  const AmityProfile({
    required this.id,
    required this.name,
    required this.branch,
    required this.year,
    required this.imageUrl,
    required this.bio,
    this.photoUrls = const [],
    this.interests = const [],
    this.isRecommended = false,
    this.isSelf = false,
    this.profileMusic,
  });

  final String id;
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
  /// Structure: { trackId: String, title: String, artist: String, previewUrl: String }
  final Map<String, dynamic>? profileMusic;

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

  AmityProfile copyWith({
    String? name,
    String? branch,
    String? year,
    String? imageUrl,
    List<String>? photoUrls,
    String? bio,
    List<String>? interests,
    bool? isRecommended,
    bool? isSelf,
    Map<String, dynamic>? profileMusic,
  }) {
    return AmityProfile(
      id: id,
      name: name ?? this.name,
      branch: branch ?? this.branch,
      year: year ?? this.year,
      imageUrl: imageUrl ?? this.imageUrl,
      photoUrls: photoUrls ?? this.photoUrls,
      bio: bio ?? this.bio,
      interests: interests ?? this.interests,
      isRecommended: isRecommended ?? this.isRecommended,
      isSelf: isSelf ?? this.isSelf,
      profileMusic: profileMusic ?? this.profileMusic,
    );
  }
}

