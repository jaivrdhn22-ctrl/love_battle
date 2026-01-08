import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/services/like_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../profile/screens/full_profile_screen.dart';

class InterestsScreen extends StatefulWidget {
  const InterestsScreen({super.key});

  @override
  State<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends State<InterestsScreen> {
  final LikeService _likeService = LikeService();
  final UserService _userService = UserService();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Interest'),
      ),
      body: SafeArea(
        child: StreamBuilder<List<String>>(
          stream: _likeService.getLikedUserIds(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Error loading interests',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: () {},
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              );
            }

            final likedUserIds = snapshot.data ?? [];
            
            // Get last 5 liked profiles (most recent first)
            final last5Ids = likedUserIds.take(5).toList();

            if (last5Ids.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(18),
                child: AppEmptyState(
                  icon: Icons.favorite_rounded,
                  title: 'No likes yet',
                  subtitle:
                      'Profiles you like will be saved here so you can revisit them anytime.',
                ),
              );
            }

            // Build list of liked profiles only (no game card)
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
              itemCount: last5Ids.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final userId = last5Ids[index];
                
                return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  future: FirebaseFirestore.instance
                      .collection('users')
                      .doc(userId)
                      .get(),
                  builder: (context, userSnapshot) {
                    if (userSnapshot.connectionState == ConnectionState.waiting) {
                      return Container(
                        height: 200,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant,
                            width: 1,
                          ),
                        ),
                        child: const Center(child: CircularProgressIndicator()),
                      );
                    }

                    if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
                      return const SizedBox.shrink();
                    }

                    final profile = _userService.documentToProfile(userSnapshot.data!);
                    if (profile == null) {
                      return const SizedBox.shrink();
                    }

                    // Photo dominant card (75% minimum photo, text below)
                    return GestureDetector(
                      onTap: () {
                        Navigator.pushNamed(
                          context,
                          AppRoutes.profile,
                          arguments: FullProfileArgs(profile: profile),
                        );
                      },
                      child: Container(
                        height: 200,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppThemeKit.radius20),
                          color: AppThemeKit.surface,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AppThemeKit.radius20),
                          child: Stack(
                            children: [
                              // Photo dominant area (75% of card)
                              Positioned.fill(
                                child: FractionallySizedBox(
                                  heightFactor: 0.75,
                                  child: Image.network(
                                    profile.primaryPhotoUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      color: AppThemeKit.surfaceVariant,
                                      alignment: Alignment.center,
                                      child: Icon(
                                        Icons.person_rounded,
                                        size: 64,
                                        color: AppThemeKit.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              // Text block below image (25% of card)
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                height: 50,
                                child: Container(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppThemeKit.spacingMD,
                                    AppThemeKit.spacingSM,
                                    AppThemeKit.spacingMD,
                                    AppThemeKit.spacingSM,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Colors.black.withOpacity(0.7),
                                      ],
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      // Name (weight 600)
                                      Text(
                                        profile.name,
                                        style: AppThemeKit.headlineSmall.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      // Year only (weight 300)
                                      if (profile.year.isNotEmpty)
                                        Text(
                                          profile.year,
                                          style: AppThemeKit.bodySmall.copyWith(
                                            color: Colors.white.withOpacity(0.9),
                                            fontWeight: FontWeight.w300,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}
