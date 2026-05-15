import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../features/profile/models/profile_model.dart';
import '../../shared/services/user_service.dart';

/// Lightweight in-memory holder for the current user's profile during Phase‑1.
final ValueNotifier<AmityProfile> userProfileNotifier = ValueNotifier(
  const AmityProfile(
    id: 'self',
    uid: 'self',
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

/// Stream subscription for Firestore profile updates
StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileStreamSubscription;

/// Applies edits to the in-memory user profile.
void updateUserProfile(AmityProfile updated) {
  userProfileNotifier.value = updated.copyWith(isSelf: true);
}

/// Start listening to Firestore profile document changes
/// This ensures userProfileNotifier stays in sync with Firestore users/{uid}
/// Automatically updates UI when profile changes in Firestore (e.g., from another device)
void startProfileStreamListener() {
  // Cancel existing subscription if any
  _profileStreamSubscription?.cancel();
  
  final userService = UserService();
  final stream = userService.getCurrentUserStream();
  
  if (stream == null) {
    // No authenticated user, keep default profile
    return;
  }

  _profileStreamSubscription = stream.listen(
    (snapshot) async {
      if (!snapshot.exists) {
        // Document doesn't exist yet, keep current value
        return;
      }

      // Ensure q_completed field exists (merge true, default false)
      final data = snapshot.data();
      if (data != null && !data.containsKey('q_completed')) {
        final userDoc = userService.currentUserDoc;
        if (userDoc != null) {
          await userDoc.set({
            'q_completed': false,
          }, SetOptions(merge: true));
        }
      }

      // Convert Firestore document to AmityProfile
      final profile = userService.documentToProfile(snapshot);
      if (profile != null) {
        // Update userProfileNotifier with latest Firestore data
        // This will trigger ValueListenableBuilder rebuilds in UI
        userProfileNotifier.value = profile.copyWith(isSelf: true);
      }
    },
    onError: (error) {
      // Silently handle errors - don't break the app if stream fails
      debugPrint('Profile stream error: $error');
    },
  );
}

/// Stop listening to Firestore profile changes
/// Call this when user logs out or app is disposed
void stopProfileStreamListener() {
  _profileStreamSubscription?.cancel();
  _profileStreamSubscription = null;
}

void setSelectedGender(String gender) {
  if (gender.isEmpty) return;
  selectedGenderNotifier.value = gender.toLowerCase();
}

String get currentGender => selectedGenderNotifier.value;

