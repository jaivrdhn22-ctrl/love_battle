import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/constants/app_ui.dart';
import '../../core/theme/theme.dart';
import '../../core/state/social_state.dart';
import '../../features/chats/screens/chat_detail_screen.dart';
import '../../features/matches/widgets/soulmate_popup.dart';
import '../../features/profile/models/profile_model.dart';
import '../../features/soulmate/services/soulmate_service.dart';
import '../../shared/services/auth_service.dart';
import '../../shared/services/like_service.dart';
import '../../shared/services/match_service.dart';
import '../../shared/services/user_service.dart';
import '../../shared/widgets/match_popup.dart';
import '../../shared/widgets/presence_indicator.dart';

/// Reusable swipe engine widget for Tinder-style card swiping
/// Handles like/pass actions, match detection, and popups
/// Works for both male and female users
class SwipeEngine extends StatefulWidget {
  const SwipeEngine({
    super.key,
    required this.profiles,
    required this.onProfileTap,
    required this.onSwipe,
    this.title = 'Discover',
    this.subtitle = 'Swipe right to Like, left to Pass. Mutual matches unlock chat.',
  });

  final List<AmityProfile> profiles;
  final ValueChanged<AmityProfile> onProfileTap;
  final VoidCallback onSwipe;
  final String title;
  final String subtitle;

  @override
  State<SwipeEngine> createState() => _SwipeEngineState();
}

class _SwipeEngineState extends State<SwipeEngine> {
  int _currentIndex = 0;
  final LikeService _likeService = LikeService();
  final MatchService _matchService = MatchService();
  final UserService _userService = UserService();
  final AuthService _authService = AuthService();
  bool _isProcessingLike = false;
  final Set<String> _processedProfiles = {};

  Future<void> _handleAction(bool liked, AmityProfile profile) async {
    if (!mounted || _isProcessingLike || _processedProfiles.contains(profile.id)) {
      return;
    }

    _processedProfiles.add(profile.id);
    if (liked) {
      setState(() => _isProcessingLike = true);
    }

    if (_currentIndex < widget.profiles.length - 1) {
      setState(() {
        _currentIndex++;
      });
    } else {
      setState(() {
        _currentIndex = widget.profiles.length;
      });
    }

    widget.onSwipe();

    if (liked) {
      _processLikeInBackground(profile);
    } else {
      socialState.pass(profile);
      if (mounted) {
        setState(() => _isProcessingLike = false);
      }
    }
  }

  Future<void> _processLikeInBackground(AmityProfile profile) async {
    try {
      await _likeService.handleLike(profile.id);

      final currentUid = _authService.currentUser?.uid ?? '';
      final matched = await _matchService.areMatched(currentUid, profile.id);

      socialState.like(profile);
      if (matched && !socialState.matchedIds.contains(profile.id)) {
        socialState.like(profile);
      }

      if (mounted) {
        if (matched) {
          try {
            final currentUserData = await _userService.getCurrentUserData();
            final currentUserPhoto = currentUserData?['photoUrl']?.toString() ?? '';
            final matchedUserPhoto = profile.primaryPhotoUrl;

            int? compatibility;
            bool isSoulmate = false;
            bool shouldShowSoulmatePopup = false;

            try {
              final compatValue = await SoulmateService.getCompatibility(
                currentUid,
                profile.id,
              );
              compatibility = compatValue;

              if (compatValue >= 90) {
                isSoulmate = true;
                final alreadyShown =
                    await SoulmateService.hasSoulmatePopupBeenShown(
                  currentUid,
                  profile.id,
                );
                shouldShowSoulmatePopup = !alreadyShown;
              }
            } catch (_) {
              compatibility = null;
              isSoulmate = false;
              shouldShowSoulmatePopup = false;
            }

            if (isSoulmate && shouldShowSoulmatePopup) {
              await SoulmateService.markSoulmatePopupAsShown(
                  currentUid, profile.id);

              final soulmateCompatibility = compatibility ?? 90;

              await showDialog(
                context: context,
                barrierDismissible: false,
                builder: (context) => SoulmatePopup(
                  currentUserPhoto: currentUserPhoto,
                  matchedUserPhoto: matchedUserPhoto,
                  matchedUserName: profile.name,
                  compatibility: soulmateCompatibility,
                  onStartChat: () {
                    Navigator.of(context).pop();
                    Navigator.pushNamed(
                      context,
                      AppRoutes.chatDetail,
                      arguments: ChatDetailArgs(profile: profile),
                    );
                  },
                  onContinueBrowsing: () {
                    Navigator.of(context).pop();
                  },
                ),
              );
            } else {
              await showDialog(
                context: context,
                barrierDismissible: false,
                builder: (context) => MatchPopup(
                  currentUserPhoto: currentUserPhoto,
                  matchedUserPhoto: matchedUserPhoto,
                  matchedUserName: profile.name,
                  currentUserUid: currentUid,
                  matchedUserUid: profile.id,
                  onStartChat: () {
                    Navigator.of(context).pop();
                    Navigator.pushNamed(
                      context,
                      AppRoutes.chatDetail,
                      arguments: ChatDetailArgs(profile: profile),
                    );
                  },
                  onContinueBrowsing: () {
                    Navigator.of(context).pop();
                  },
                ),
              );
            }
          } catch (_) {}
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Liked"),
              duration: Duration(milliseconds: 1100),
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isProcessingLike = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardHeight =
        (MediaQuery.sizeOf(context).height * 0.56).clamp(340, 520).toDouble();

    if (widget.profiles.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: Text(
          'Profiles will appear here once verified.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      );
    }

    final hasMore = _currentIndex < widget.profiles.length;
    final AmityProfile? activeProfile =
        hasMore ? widget.profiles[_currentIndex] : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          widget.subtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: cardHeight,
          child: hasMore && activeProfile != null
              ? Center(
                  child: AnimatedSwitcher(
                    duration: AppUI.med,
                    switchInCurve: AppUI.curve,
                    switchOutCurve: AppUI.curve,
                    transitionBuilder: (child, anim) {
                      return FadeTransition(
                        opacity: anim,
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.98, end: 1).animate(anim),
                          child: child,
                        ),
                      );
                    },
                    child: Dismissible(
                      key: ValueKey(activeProfile.id),
                      direction: DismissDirection.horizontal,
                      background: _SwipeBackground(
                        icon: Icons.favorite_rounded,
                        label: 'Like',
                        alignment: Alignment.centerLeft,
                        color: theme.colorScheme.primary.withValues(alpha: 16),
                        iconColor: theme.colorScheme.primary,
                      ),
                      secondaryBackground: _SwipeBackground(
                        icon: Icons.close_rounded,
                        label: 'Pass',
                        alignment: Alignment.centerRight,
                        color: theme.colorScheme.error.withValues(alpha: 12),
                        iconColor: theme.colorScheme.error,
                      ),
                      onDismissed: (direction) {
                        try {
                          final liked = direction != DismissDirection.endToStart;
                          _handleAction(liked, activeProfile);
                        } catch (_) {
                          if (mounted) {
                            if (_currentIndex < widget.profiles.length - 1) {
                              setState(() {
                                _currentIndex++;
                              });
                            } else {
                              setState(() {
                                _currentIndex = widget.profiles.length;
                              });
                            }
                          }
                        }
                      },
                      child: _SwipeCard(
                        profile: activeProfile,
                        onProfileTap: () => widget.onProfileTap(activeProfile),
                      ),
                    ),
                  ),
                )
              : Center(
                  child: Text(
                    "You've seen all profiles for now.\nNew drops arrive soon.",
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _SwipeCard extends StatelessWidget {
  const _SwipeCard({
    required this.profile,
    required this.onProfileTap,
  });

  final AmityProfile profile;
  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heroTag = 'profile-photo-${profile.id}';

    return InkWell(
      borderRadius: BorderRadius.circular(AppUI.r28),
      onTap: onProfileTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppUI.r28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 3),
              blurRadius: 11,
              offset: const Offset(0, 5),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 2.5),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppUI.r28),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: Hero(
                  tag: heroTag,
                  child: Image.network(
                    profile.primaryPhotoUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: theme.colorScheme.surfaceContainerHighest,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.person_rounded,
                        size: 48,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
              // Online status indicator - top-right overlay
              FutureBuilder<bool>(
                future: SharedPreferences.getInstance().then((prefs) => prefs.getBool('showOnlineStatus') ?? true),
                builder: (context, snapshot) {
                  final showOnlineStatus = snapshot.data ?? true;
                  return Positioned(
                    top: AppThemeKit.spacingMD,
                    right: AppThemeKit.spacingMD,
                    child: PresenceIndicator(
                      userId: profile.id,
                      showOnlineStatus: showOnlineStatus,
                    ),
                  );
                },
              ),
              // Overlay bottom 20% of the PHOTO with gradient
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: (MediaQuery.sizeOf(context).height * 0.56 * 0.20).clamp(60, 120).toDouble(),
                child: DecoratedBox(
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
                ),
              ),
              // Text overlay on bottom 20% of photo
              Positioned(
                left: AppThemeKit.spacingMD,
                right: AppThemeKit.spacingMD,
                bottom: AppThemeKit.spacingMD,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Name (weight 600)
                    Text(
                      profile.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppThemeKit.headlineSmall.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // Course + year (weight 300)
                    Text(
                      '${profile.branch} • ${profile.year}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppThemeKit.subtitle.copyWith(
                        color: Colors.white.withOpacity(0.9),
                        fontWeight: FontWeight.w300,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // 2 interests chips grey default
                    if (profile.interests.isNotEmpty)
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: profile.interests.take(2).map((interest) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              interest,
                              style: AppThemeKit.caption.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w300,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground({
    required this.icon,
    required this.label,
    required this.alignment,
    required this.color,
    required this.iconColor,
  });

  final IconData icon;
  final String label;
  final Alignment alignment;
  final Color color;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLeft = alignment == Alignment.centerLeft;
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppUI.r28),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: isLeft
            ? [
                Icon(icon, color: iconColor),
                const SizedBox(width: 10),
                Text(
                  label,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: iconColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ]
            : [
                Text(
                  label,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: iconColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 10),
                Icon(icon, color: iconColor),
              ],
      ),
    );
  }
}

