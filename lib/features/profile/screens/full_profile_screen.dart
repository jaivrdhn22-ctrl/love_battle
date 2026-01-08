import 'package:flutter/material.dart';

import '../../../core/state/social_state.dart';
import '../../../core/constants/app_routes.dart';
import '../../../shared/services/like_service.dart';
import '../../../shared/services/match_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/match_popup.dart';
import '../../chats/screens/chat_detail_screen.dart';
import '../models/profile_model.dart';
import '../../soulmate/services/soulmate_service.dart';
import '../../matches/widgets/soulmate_popup.dart';

class FullProfileArgs {
  const FullProfileArgs({required this.profile});

  final AmityProfile profile;
}

class FullProfileScreen extends StatefulWidget {
  const FullProfileScreen({super.key, required this.args});

  final FullProfileArgs args;

  @override
  State<FullProfileScreen> createState() => _FullProfileScreenState();
}

class _FullProfileScreenState extends State<FullProfileScreen> {
  int _activePhotoIndex = 0;
  final LikeService _likeService = LikeService();
  final MatchService _matchService = MatchService();
  final UserService _userService = UserService();
  final AuthService _authService = AuthService();
  bool _isProcessingLike = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = widget.args.profile;
    final heroTag = 'profile-photo-${profile.id}';
    final expandedHeight =
        (MediaQuery.sizeOf(context).height * 0.55).clamp(360, 520).toDouble();

    return AnimatedBuilder(
      animation: socialState,
      builder: (context, _) {
        final liked = socialState.isLiked(profile.id);
        final passed = socialState.isPassed(profile.id);
        final matched = socialState.isMatched(profile.id);

        return Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: expandedHeight,
                title: Text(profile.name),
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      PageView.builder(
                        itemCount: profile.photos.length,
                        onPageChanged: (i) =>
                            setState(() => _activePhotoIndex = i),
                        itemBuilder: (context, index) {
                          final url = profile.photos[index];
                          if (url.trim().isEmpty) {
                            final placeholder = Container(
                              color: theme.colorScheme.surfaceContainerHighest,
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.person_rounded,
                                size: 64,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            );
                            return index == 0
                                ? Hero(tag: heroTag, child: placeholder)
                                : placeholder;
                          }
                          final image = Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: theme.colorScheme.surfaceContainerHighest,
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.broken_image_rounded,
                                size: 56,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          );
                          return index == 0
                              ? Hero(tag: heroTag, child: image)
                              : image;
                        },
                      ),
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 13),
                                Colors.black.withValues(alpha: 140),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              profile.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              softWrap: true,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${profile.branch} • ${profile.year}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              softWrap: true,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: Colors.white.withValues(alpha: 235),
                                fontWeight: FontWeight.w300,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _DotsIndicator(
                              count: profile.photos.length,
                              activeIndex: _activePhotoIndex,
                              activeColor: Colors.white,
                              inactiveColor:
                                  Colors.white.withValues(alpha: 89),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Bio',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                profile.bio,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color:
                                      theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (profile.interests.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Interests',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: profile.interests
                                      .map((e) => Chip(label: Text(e)))
                                      .toList(growable: false),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (matched) ...[
                        const SizedBox(height: 24),
                        Card(
                          color: theme.colorScheme.primaryContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.favorite_rounded,
                                  color: theme
                                      .colorScheme.onPrimaryContainer,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Mutual match unlocked. Open chat from the Match tab.',
                                    style: theme.textTheme.bodyMedium
                                        ?.copyWith(
                                      color: theme.colorScheme
                                          .onPrimaryContainer,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: (liked || passed)
                          ? null
                          : () {
                              socialState.pass(profile);
                              Navigator.of(context).pop();
                            },
                      icon: const Icon(Icons.close_rounded),
                      label: Text(passed ? 'Passed' : 'Pass'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: (liked || passed || _isProcessingLike)
                          ? null
                          : () async {
                              setState(() => _isProcessingLike = true);
                              try {
                                // Save like to Firestore
                                await _likeService.handleLike(profile.id);

                                // Check if matched
                                final currentUid =
                                    _authService.currentUser?.uid ?? '';
                                final isNowMatch =
                                    await _matchService.areMatched(
                                  currentUid,
                                  profile.id,
                                );

                                // Update in-memory state for UI consistency
                                socialState.like(profile);
                                if (isNowMatch &&
                                    !socialState.matchedIds
                                        .contains(profile.id)) {
                                  socialState.like(profile);
                                }

                                if (mounted) {
                                  if (isNowMatch) {
                                    // Show match popup (soulmate or normal based on compatibility)
                                    // Wrap all logic in try-catch to prevent crashes
                                    try {
                                      final currentUserData = await _userService.getCurrentUserData();
                                      final currentUserPhoto = currentUserData?['photoUrl']?.toString() ?? '';
                                      final matchedUserPhoto = profile.primaryPhotoUrl;
                                      
                                      Navigator.of(context).pop(); // Close profile screen first
                                      
                                      // Check compatibility to determine which popup to show
                                      int? compatibility;
                                      bool isSoulmate = false;
                                      bool shouldShowSoulmatePopup = false;
                                      
                                      try {
                                        final compatValue = await SoulmateService.getCompatibility(
                                          currentUid,
                                          profile.id,
                                        );
                                        compatibility = compatValue;
                                        
                                        // Check if soulmate (>= 90%) and if popup hasn't been shown before
                                        if (compatValue >= 90) {
                                          isSoulmate = true;
                                          // Check if popup was already shown for this pair
                                          final alreadyShown = await SoulmateService.hasSoulmatePopupBeenShown(
                                            currentUid,
                                            profile.id,
                                          );
                                          shouldShowSoulmatePopup = !alreadyShown;
                                        }
                                      } catch (e) {
                                        // Fail-safe: if compatibility check fails, fallback to normal popup
                                        compatibility = null;
                                        isSoulmate = false;
                                        shouldShowSoulmatePopup = false;
                                      }
                                      
                                      // Show soulmate popup only if compatibility >= 90% AND not shown before
                                      // Note: isSoulmate is only true when compatibility != null && >= 90
                                      if (isSoulmate && shouldShowSoulmatePopup) {
                                        // Mark as shown BEFORE displaying to prevent race conditions
                                        await SoulmateService.markSoulmatePopupAsShown(currentUid, profile.id);
                                        
                                        // compatibility is guaranteed to be non-null here because isSoulmate is true
                                        final soulmateCompatibility = compatibility ?? 90; // Fallback for safety
                                        await showDialog(
                                          context: context,
                                          barrierDismissible: false,
                                          builder: (dialogContext) => SoulmatePopup(
                                            currentUserPhoto: currentUserPhoto,
                                            matchedUserPhoto: matchedUserPhoto,
                                            matchedUserName: profile.name,
                                            compatibility: soulmateCompatibility,
                                            onStartChat: () {
                                              Navigator.of(dialogContext).pop(); // Close popup
                                              Navigator.pushNamed(
                                                context,
                                                AppRoutes.chatDetail,
                                                arguments: ChatDetailArgs(profile: profile),
                                              );
                                            },
                                            onContinueBrowsing: () {
                                              Navigator.of(dialogContext).pop(); // Close popup
                                            },
                                          ),
                                        );
                                      } else {
                                        // Show normal match popup (either not soulmate, or soulmate already shown)
                                        await showDialog(
                                          context: context,
                                          barrierDismissible: false,
                                          builder: (dialogContext) => MatchPopup(
                                            currentUserPhoto: currentUserPhoto,
                                            matchedUserPhoto: matchedUserPhoto,
                                            matchedUserName: profile.name,
                                            currentUserUid: currentUid,
                                            matchedUserUid: profile.id,
                                            onStartChat: () {
                                              Navigator.of(dialogContext).pop(); // Close popup
                                              Navigator.pushNamed(
                                                context,
                                                AppRoutes.chatDetail,
                                                arguments: ChatDetailArgs(profile: profile),
                                              );
                                            },
                                            onContinueBrowsing: () {
                                              Navigator.of(dialogContext).pop(); // Close popup
                                            },
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      // Fail-safe: if popup logic fails completely, show normal popup
                                      try {
                                        Navigator.of(context).pop(); // Close profile screen if still open
                                        
                                        final currentUserData = await _userService.getCurrentUserData();
                                        final currentUserPhoto = currentUserData?['photoUrl']?.toString() ?? '';
                                        final matchedUserPhoto = profile.primaryPhotoUrl;
                                        
                                        await showDialog(
                                          context: context,
                                          barrierDismissible: false,
                                          builder: (dialogContext) => MatchPopup(
                                            currentUserPhoto: currentUserPhoto,
                                            matchedUserPhoto: matchedUserPhoto,
                                            matchedUserName: profile.name,
                                            currentUserUid: currentUid,
                                            matchedUserUid: profile.id,
                                            onStartChat: () {
                                              Navigator.of(dialogContext).pop();
                                              Navigator.pushNamed(
                                                context,
                                                AppRoutes.chatDetail,
                                                arguments: ChatDetailArgs(profile: profile),
                                              );
                                            },
                                            onContinueBrowsing: () {
                                              Navigator.of(dialogContext).pop();
                                            },
                                          ),
                                        );
                                      } catch (fallbackError) {
                                        // Ultimate fail-safe: silently ignore to prevent crash
                                      }
                                    }
                                  } else {
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text("Liked"),
                                      ),
                                    );
                                    Navigator.of(context).pop();
                                  }
                                }
                              } catch (e) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(
                                    SnackBar(
                                      content: Text(
                                          'Error: ${e.toString()}'),
                                      backgroundColor:
                                          Theme.of(context)
                                              .colorScheme
                                              .error,
                                    ),
                                  );
                                }
                              } finally {
                                if (mounted) {
                                  setState(() => _isProcessingLike = false);
                                }
                              }
                            },
                      icon: const Icon(Icons.favorite_rounded),
                      label: Text(liked ? 'Liked' : 'Like'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DotsIndicator extends StatelessWidget {
  const _DotsIndicator({
    required this.count,
    required this.activeIndex,
    required this.activeColor,
    required this.inactiveColor,
  });

  final int count;
  final int activeIndex;
  final Color activeColor;
  final Color inactiveColor;

  @override
  Widget build(BuildContext context) {
    if (count <= 1) return const SizedBox.shrink();
    return Row(
      children: List.generate(
        count,
        (i) => AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.only(right: 6),
          width: i == activeIndex ? 20 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: i == activeIndex ? activeColor : inactiveColor,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
  }
}


