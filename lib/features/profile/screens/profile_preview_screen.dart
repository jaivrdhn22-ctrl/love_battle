import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';

import '../../../features/profile/models/profile_model.dart';
import '../../../shared/services/like_service.dart';
import '../../../shared/widgets/card.dart';

class ProfilePreviewScreen extends StatelessWidget {
  const ProfilePreviewScreen({
    super.key,
    AmityProfile? profile,
    this.fromLikedYou = false,
  }) : profile = profile ??
            const AmityProfile(
              id: 'preview-fallback',
              uid: 'preview-fallback',
              name: 'Amity Student',
              branch: 'B.Tech',
              year: '3rd Year',
              imageUrl:
                  'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
              bio: 'Preview profile.',
              interests: ['Campus', 'Clubs', 'Music'],
            );

  final AmityProfile profile;
  final bool fromLikedYou;

  Future<void> _handleMatchBack(BuildContext context) async {
    await LikeService().handleLike(profile.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✨ It\'s a match!')),
      );
      AppNavigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final horizontalPadding = mediaQuery.size.width > 480 ? 24.0 : 12.0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      bottomNavigationBar: fromLikedYou
          ? SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                    horizontalPadding, 12, horizontalPadding, 16),
                child: ElevatedButton(
                  onPressed: () => _handleMatchBack(context),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Match Back 💖',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            )
          : null,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: PremiumProfileCard(profile: profile),
                ),
              ),
            ),
            Positioned(
              top: 14,
              left: 10,
              child: IconButton(
                onPressed: () => AppNavigator.pop(context),
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}