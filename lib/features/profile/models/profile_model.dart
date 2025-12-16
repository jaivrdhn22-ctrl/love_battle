class AmityProfile {
  const AmityProfile({
    required this.id,
    required this.name,
    required this.branch,
    required this.year,
    required this.imageUrl,
    required this.bio,
    this.interests = const [],
    this.isRecommended = false,
    this.isSelf = false,
  });

  final String id;
  final String name;
  final String branch;
  final String year;
  final String imageUrl;
  final String bio;
  final List<String> interests;
  final bool isRecommended;
  final bool isSelf;

  AmityProfile copyWith({
    String? name,
    String? branch,
    String? year,
    String? imageUrl,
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
      bio: bio ?? this.bio,
      interests: interests ?? this.interests,
      isRecommended: isRecommended ?? this.isRecommended,
      isSelf: isSelf ?? this.isSelf,
    );
  }
}

