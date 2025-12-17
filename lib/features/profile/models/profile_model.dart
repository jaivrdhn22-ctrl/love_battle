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

  List<String> get photos {
    final merged = <String>[
      ...photoUrls,
      if (imageUrl.isNotEmpty) imageUrl,
    ].map((e) => e.trim()).where((e) => e.isNotEmpty).toList(growable: false);
    return merged.isEmpty ? const [''] : merged;
  }

  String get primaryPhotoUrl => photos.first;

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
    );
  }
}

