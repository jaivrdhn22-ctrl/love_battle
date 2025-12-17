import 'package:flutter/foundation.dart';

import '../../features/profile/models/profile_model.dart';

/// Lightweight in-memory holder for the current user's profile during Phase‑1.
final ValueNotifier<AmityProfile> userProfileNotifier = ValueNotifier(
  const AmityProfile(
    id: 'self',
    name: 'You',
    branch: 'B.Tech CSE',
    year: '3rd Year',
    imageUrl: 'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
    photoUrls: [
      'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
      'https://images.pexels.com/photos/220453/pexels-photo-220453.jpeg',
    ],
    bio:
        'Tell Amity what makes you unique. Add your branch, year and a short bio.',
    interests: [
      'Coding',
      'Late-night walks',
      'Campus fests',
    ],
    isSelf: true,
  ),
);

/// Gender selected during onboarding (female-first default).
final ValueNotifier<String> selectedGenderNotifier = ValueNotifier('female');

/// Applies edits to the in-memory user profile.
void updateUserProfile(AmityProfile updated) {
  userProfileNotifier.value = updated.copyWith(isSelf: true);
}

void setSelectedGender(String gender) {
  if (gender.isEmpty) return;
  selectedGenderNotifier.value = gender.toLowerCase();
}

String get currentGender => selectedGenderNotifier.value;

