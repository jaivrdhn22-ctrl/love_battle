import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../shared/services/like_service.dart';
import '../../../shared/services/match_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/amor_loader.dart';
import '../../profile/screens/full_profile_screen.dart';
import '../../profile/models/profile_model.dart';
import '../../matches/screens/matches_screen.dart';

class InterestsScreen extends StatefulWidget {
  const InterestsScreen({super.key});

  @override
  State<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends State<InterestsScreen> {
  final AuthService _authService = AuthService();
  int currentIndex = 0;

  void setIndex(int index) {
    if (currentIndex == index) return;
    setState(() {
      currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = _authService.currentUser?.uid;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (currentUid == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: const Center(
          child: AmorLoader(fullScreen: true),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              height: 44,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth / 2;

                  return Stack(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(30),
                          color: isDark
                              ? Colors.white.withOpacity(0.06)
                              : Colors.black.withOpacity(0.04),
                        ),
                      ),
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeInOut,
                        left: currentIndex * width,
                        top: 0,
                        bottom: 0,
                        width: width,
                        child: Container(
                          margin: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            gradient: const LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                Color(0xFFFF6B9D),
                                Color(0xFFD8B4FE),
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFD8B4FE).withOpacity(0.24),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          _buildTab('Matches', 0),
                          _buildTab('Interest', 1),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: IndexedStack(
              index: currentIndex,
              children: [
                const MatchesScreen(),
                _InterestsListView(currentUid: currentUid),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTab(String text, int index) {
    final isSelected = currentIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setIndex(index),
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : Colors.grey,
            ),
          ),
        ),
      ),
    );
  }
}

class _InterestsListView extends StatefulWidget {
  const _InterestsListView({required this.currentUid});

  final String currentUid;

  @override
  State<_InterestsListView> createState() => _InterestsListViewState();
}

class _InterestsListViewState extends State<_InterestsListView> {
  final LikeService _likeService = LikeService();
  final MatchService _matchService = MatchService();
  final UserService _userService = UserService();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: StreamBuilder<List<String>>(
        stream: _likeService.getLikedUserIds(),
        builder: (context, likedSnapshot) {
          // Premium loading: single centered loader, hide UI
          if (likedSnapshot.connectionState == ConnectionState.waiting &&
              likedSnapshot.data == null) {
            return const Center(child: AmorLoader(fullScreen: true));
          }

          if (likedSnapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Error loading interests',
                    style: AppThemeKit.bodyMedium(context).copyWith(
                      color: AppColors.error,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () {
                      setState(() {});
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          final likedUserIds = likedSnapshot.data ?? [];

          // Get matched user IDs to filter them out
          return StreamBuilder<List<String>>(
            stream: _matchService.getMatchedUserIds(),
            builder: (context, matchedSnapshot) {
              final matchedUserIds = matchedSnapshot.data ?? <String>{};

              // Filter out matched users only (profileViews filtering removed - handled per-row)
              final filteredUserIds = likedUserIds
                  .where((userId) => !matchedUserIds.contains(userId))
                  .toList();

              if (filteredUserIds.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(18),
                  child: AppEmptyState(
                    icon: Icons.favorite_rounded,
                    title: 'No interests right now',
                    subtitle: 'People you like will appear here ✨',
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
                itemCount: filteredUserIds.length,
                separatorBuilder: (_, __) => const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  final userId = filteredUserIds[index];

                  return FutureBuilder<
                      DocumentSnapshot<Map<String, dynamic>>>(
                    future: FirebaseFirestore.instance
                        .collection('users')
                        .doc(userId)
                        .get(),
                    builder: (context, userSnapshot) {
                      // Premium UX: no inline loaders - show placeholder or skip
                      if (userSnapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const SizedBox.shrink();
                      }

                      if (!userSnapshot.hasData ||
                          !userSnapshot.data!.exists) {
                        return const SizedBox.shrink();
                      }

                      final profile = _userService
                          .documentToProfile(userSnapshot.data!);
                      if (profile == null) {
                        return const SizedBox.shrink();
                      }

                      return _buildInterestRow(
                        profile,
                        widget.currentUid,
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildInterestRow(AmityProfile profile, String currentUid) {
    final targetUid = profile.id;

    // Fetch like and profileView documents to determine status
    // Like document: likes/{currentUid}_{targetUid}
    // ProfileView document: profileViews/{targetUid}_{currentUid}
    // Using StreamBuilder to reactively update status when documents change
    final likeStream = FirebaseFirestore.instance
        .collection('likes')
        .doc('${currentUid}_$targetUid')
        .snapshots();
    final profileViewStream = FirebaseFirestore.instance
        .collection('profileViews')
        .doc('${targetUid}_$currentUid')
        .snapshots();

    return StreamBuilder<DocumentSnapshot>(
      stream: likeStream,
      builder: (context, likeSnapshot) {
        return StreamBuilder<DocumentSnapshot>(
          stream: profileViewStream,
          builder: (context, profileViewSnapshot) {
            // Premium UX: no inline loaders - show placeholder or skip
            if (!likeSnapshot.hasData) {
              return const SizedBox.shrink();
            }

            // ✅ FIXED: Removed the check that was hiding rows when like didn't exist
            // The list has already filtered out non-existent likes
            // This row should always show if it's in the filteredUserIds list

            // ✅ SIMPLIFIED & CORRECT STATUS LOGIC
            String statusText = 'Interest sent';

            // Only flip status if the view happened via PASS / SKIP
            if (profileViewSnapshot.hasData &&
                profileViewSnapshot.data!.exists) {
              final viewData =
                  profileViewSnapshot.data!.data() as Map<String, dynamic>?;

              if (viewData?['source'] == 'pass') {
                statusText = 'Profile viewed';
              }
            }

            return Container(
              decoration: BoxDecoration(
                color: context.colors.surface,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: context.colors.textPrimary.withOpacity(0.06),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: AppThemeKit.rosePink.withOpacity(0.06),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    AppNavigator.pushNamed(
                      context,
                      AppRoutes.profile,
                      arguments: FullProfileArgs(
                        profile: profile,
                        readOnly: true,
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        // Circular avatar (52px with shadow)
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(26),
                            child: Image.network(
                              profile.primaryPhotoUrl,
                              width: 52,
                              height: 52,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 52,
                                height: 52,
                                color: AppThemeKit.surfaceVariant,
                                child: Icon(
                                  Icons.person_rounded,
                                  size: 28,
                                  color: AppThemeKit.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        // Name and status
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                profile.name,
                                style: AppThemeKit.bodyLarge(context).copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: context.colors.textPrimary,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                statusText,
                                style: AppThemeKit.bodySmall(context).copyWith(
                                  color: context.colors.textSecondary,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Three-dot menu
                        PopupMenuButton<String>(
                          icon: Icon(
                            Icons.more_vert_rounded,
                            color:
                                AppThemeKit.textSecondary.withOpacity(0.6),
                            size: 20,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppThemeKit.radius16,
                            ),
                          ),
                          itemBuilder: (context) => [
                            PopupMenuItem<String>(
                              value: 'remove',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: AppColors.error,
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    'Remove interest',
                                    style: AppThemeKit.bodyMedium(context).copyWith(
                                      color: AppColors.error,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          onSelected: (value) {
                            if (value == 'remove') {
                              _handleRemoveInterest(
                                profile.id,
                                currentUid,
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _handleRemoveInterest(
    String targetUid,
    String currentUid,
  ) async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppThemeKit.radius20),
        ),
        title: Text(
          'Remove interest?',
          style: AppThemeKit.headlineSmall(context),
        ),
        content: Text(
          'This will remove your interest quietly.',
          style: AppThemeKit.bodyMedium(context),
        ),
        actions: [
          TextButton(
            onPressed: () => AppNavigator.pop(context, false),
            child: Text(
              'Cancel',
              style: AppThemeKit.bodyMedium(context).copyWith(
                color: AppThemeKit.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              AppNavigator.pop(context, true);
            },
            child: Text(
              'Remove',
              style: AppThemeKit.bodyMedium(context).copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      // Delete the like document
      final docId = '${currentUid}_${targetUid}';
      await FirebaseFirestore.instance
          .collection('likes')
          .doc(docId)
          .delete();

      // The list will update automatically via StreamBuilder
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Interest removed',
              style: AppThemeKit.bodyMedium(context).copyWith(
                color: AppColors.onPrimary,
              ),
            ),
            backgroundColor: AppThemeKit.textSecondary,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppThemeKit.radius16),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error removing interest',
              style: AppThemeKit.bodyMedium(context).copyWith(
                color: AppColors.onError,
              ),
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppThemeKit.radius16),
            ),
          ),
        );
      }
    }
  }
}