import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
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
import '../../features/music/controllers/global_audio_controller.dart';
import '../../features/music/data/models/profile_music_model.dart' as music_model;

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

class _SwipeEngineState extends State<SwipeEngine> with WidgetsBindingObserver {
  int _currentIndex = 0;
  final LikeService _likeService = LikeService();
  final MatchService _matchService = MatchService();
  final UserService _userService = UserService();
  final AuthService _authService = AuthService();
  bool _isProcessingLike = false;
  
  // Global audio controller instance (singleton)
  final GlobalAudioController _audioController = GlobalAudioController();
  
  // Track last played profile to avoid rebuild loops
  String? _lastPlayedProfileId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _audioController.stop();
    }
  }

  Future<void> _handleAction(bool liked, AmityProfile profile) async {
    if (!mounted || _isProcessingLike) {
      debugPrint('❌ Skipped: !mounted or _isProcessingLike');
      return;
    }

    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) {
      debugPrint('❌ Skipped: FirebaseAuth not ready - currentUser is null');
      return;
    }

    debugPrint('🎯 Handling ${liked ? 'LIKE' : 'PASS'} for ${profile.name} (${profile.id})');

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

    debugPrint('👤 Current UID: $currentUid');

    if (liked) {
      // Fire-and-forget like processing
      _processLikeInBackground(profile);
      // ✅ MOVE: Call onSwipe after processing starts
      widget.onSwipe();
    } else {
      // ✅ PASS GESTURE DETECTED
      debugPrint('🔥🔥🔥 PASS GESTURE DETECTED 🔥🔥🔥');
      debugPrint('📝 Attempting to write profileView for ${profile.name}');
      debugPrint('  → currentUid (viewer): $currentUid');
      debugPrint('  → profile.id (target): ${profile.id}');
      
      try {
        // ✅ FIX: Document ID must match interests_screen.dart format
        // interests_screen.dart line 170: doc('${targetUid}_$currentUid')
        // When User A views interests for User B: targetUid=B, currentUid=A → profileViews/{B}_{A}
        // When User B passes User A: currentUid=B, profile.id=A
        // We need to create: profileViews/{B}_{A} = profileViews/{currentUid}_{profile.id}
        final docId = '${currentUid}_${profile.id}';
        debugPrint('📤 Writing to Firestore: profileViews/$docId');
        debugPrint('  → Document ID format matches interests_screen: {targetUid}_{currentUid}');
        debugPrint('  → For interests screen lookup: targetUid=$currentUid, currentUid=${profile.id}');
        
        await FirebaseFirestore.instance
            .collection('profileViews')
            .doc(docId)
            .set({
          'viewerUid': currentUid,
          'targetUid': profile.id,
          'createdAt': FieldValue.serverTimestamp(),
          'source': 'pass',
        }, SetOptions(merge: true));
        
        // ✅ DEBUG: Confirm successful write
        debugPrint('✅✅✅ FIRESTORE WRITE SUCCESS ✅✅✅');
        debugPrint('  → Document: profileViews/$docId');
        debugPrint('  → viewerUid: $currentUid');
        debugPrint('  → targetUid: ${profile.id}');
        debugPrint('  → source: pass');
        
      } catch (e) {
        // ✅ DEBUG: Print detailed error
        debugPrint('❌❌❌ PROFILE VIEW WRITE FAILED ❌❌❌');
        debugPrint('  → Error: $e');
        if (e is FirebaseException) {
          debugPrint('  → Firebase Error Code: ${e.code}');
          debugPrint('  → Firebase Error Message: ${e.message}');
        }
        debugPrint('  → Stack Trace: ${StackTrace.current}');
      }

      // ✅ MOVE: Call onSwipe after Firestore writes complete
      widget.onSwipe();

      socialState.pass(profile);
      debugPrint('🎯 Local state updated: passed ${profile.name}');
    }

    // Only set processing to false for pass actions (like actions handle it internally)
    if (!liked && mounted) {
      setState(() => _isProcessingLike = false);
      debugPrint('🔄 UI state reset: _isProcessingLike = false');
    }
  }

  Future<void> _processLikeInBackground(AmityProfile profile) async {
    debugPrint('❤️ Processing like for ${profile.name}');
    
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) {
      debugPrint('❌ Cannot process like: FirebaseAuth not ready - currentUser is null');
      if (mounted) {
        setState(() => _isProcessingLike = false);
      }
      return;
    }
    
    try {
      await _likeService.handleLike(profile.id);
      debugPrint('✅ Like sent to Firestore');

      final matched = await _matchService.areMatched(currentUid, profile.id);
      
      debugPrint(matched ? '🎉 MATCH DETECTED!' : 'No match yet');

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

              // Stop audio before showing match popup
              await _audioController.stop();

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
              // Stop audio before showing match popup
              await _audioController.stop();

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
          } catch (e) {
            debugPrint('❌ Error showing match popup: $e');
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Liked"),
              duration: Duration(milliseconds: 1100),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('❌ Error in _processLikeInBackground: $e');
    } finally {
      if (mounted) {
        setState(() => _isProcessingLike = false);
        debugPrint('🔄 Like processing complete');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // ✅ FINAL CONFIRMATION TEST: Add at VERY TOP of build()
    debugPrint('🧱 SwipeEngine build called');
    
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

    // Handle music autoplay when activeProfile changes (using post-frame callback to avoid rebuild loops)
    if (activeProfile != null && _lastPlayedProfileId != activeProfile.id) {
      _lastPlayedProfileId = activeProfile.id;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        music_model.ProfileMusic? music;

        // Extract music data - check for musicData field first (if it exists), then fallback to music field
        try {
          Map<String, dynamic>? musicDataMap;
          
          // Try to access musicData using dynamic access (in case it's added later)
          // For now, we'll primarily use the existing music field
          final profileMap = activeProfile as dynamic;
          if (profileMap.musicData != null && profileMap.musicData is Map) {
            musicDataMap = Map<String, dynamic>.from(profileMap.musicData);
          } else if (activeProfile.music != null) {
            // Convert existing music object to map
            musicDataMap = activeProfile.music!.toMap();
            
            // Convert Timestamp/DateTime to ISO string for new model
            if (musicDataMap['addedAt'] != null) {
              if (musicDataMap['addedAt'] is Timestamp) {
                musicDataMap['addedAt'] = (musicDataMap['addedAt'] as Timestamp).toDate().toIso8601String();
              } else if (musicDataMap['addedAt'] is DateTime) {
                musicDataMap['addedAt'] = (musicDataMap['addedAt'] as DateTime).toIso8601String();
              }
            } else {
              musicDataMap['addedAt'] = DateTime.now().toIso8601String();
            }
            
            // Ensure all required fields for new model are present
            musicDataMap['imageUrl'] ??= '';
            musicDataMap['startMs'] ??= 0;
            musicDataMap['durationMs'] ??= 15000;
          }
          
          // Convert to new ProfileMusic model if we have valid data
          if (musicDataMap != null) {
            music = music_model.ProfileMusic.fromMap(musicDataMap);
          }
        } catch (_) {
          // Silent error handling - if conversion fails, music remains null
          music = null;
        }

        _audioController.onProfileVisible(
          activeProfile.id,
          music,
        );
      });
    }

    // Stop audio when no profiles left
    if (!hasMore && _lastPlayedProfileId != null) {
      _lastPlayedProfileId = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _audioController.stop();
        }
      });
    }

    return StreamBuilder<User?>(
      stream: _authService.authStateChanges,
      builder: (context, authSnapshot) {
        final isAuthReady = authSnapshot.hasData && authSnapshot.data != null;
        
        if (!isAuthReady) {
          debugPrint('⏳ Auth not ready - showing loading state');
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
                child: Center(
                  child: Opacity(
                    opacity: 0.5,
                    child: hasMore && activeProfile != null
                        ? _SwipeCard(
                            profile: activeProfile,
                            onProfileTap: () {},
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                fontSize: 20,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              widget.subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 13,
                letterSpacing: 0.1,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: cardHeight,
              child: hasMore && activeProfile != null
                  ? Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, anim) {
                          return FadeTransition(
                            opacity: CurvedAnimation(
                              parent: anim,
                              curve: Curves.easeOutCubic,
                            ),
                            child: ScaleTransition(
                              scale: Tween<double>(begin: 0.97, end: 1.0).animate(
                                CurvedAnimation(
                                  parent: anim,
                                  curve: Curves.easeOutCubic,
                                ),
                              ),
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
                            color: theme.colorScheme.primary.withValues(alpha: 10),
                            iconColor: theme.colorScheme.primary,
                          ),
                          secondaryBackground: _SwipeBackground(
                            icon: Icons.close_rounded,
                            label: 'Pass',
                            alignment: Alignment.centerRight,
                            color: theme.colorScheme.error.withValues(alpha: 6),
                            iconColor: theme.colorScheme.error,
                          ),
                          onDismissed: (direction) async {
                            // ✅ FINAL CONFIRMATION TEST: Add INSIDE onDismissed BEFORE try-catch
                            debugPrint('🔥 onDismissed CALLED');
                            
                            // Stop audio immediately on swipe
                            await _audioController.stopForSwipe();
                            
                            debugPrint('🎯 Dismissible triggered: ${direction == DismissDirection.endToStart ? 'PASS' : 'LIKE'}');
                            try {
                              final liked = direction != DismissDirection.endToStart;
                              _handleAction(liked, activeProfile);
                            } catch (e) {
                              debugPrint('❌ Error in onDismissed: $e');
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
      },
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

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 8 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppUI.r28),
                boxShadow: [
                  // Premium layered shadows - floating effect
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 3),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                    spreadRadius: -2,
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 2),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                    spreadRadius: -1,
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 1.5),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                    spreadRadius: 0,
                  ),
                ],
              ),
              child: child,
            ),
          ),
        );
      },
      child: Stack(
        children: [
          // Main card content - vertical scrolling enabled
          Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppUI.r28),
                side: BorderSide(
                  color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
                  width: 0.5,
                ),
              ),
              child: Stack(
                children: [
                  // IMAGE ONLY — NO TAP HERE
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
                  
                  // 🎬 CINEMATIC GRADIENT OVERLAY - Ultra-soft premium gradient
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: (MediaQuery.sizeOf(context).height * 0.56 * 0.30).clamp(90, 160).toDouble(),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.25),
                            Colors.black.withOpacity(0.50),
                            Colors.black.withOpacity(0.70), // Premium deep black for readability
                          ],
                          stops: const [0.0, 0.4, 0.7, 1.0],
                        ),
                      ),
                    ),
                  ),
                  
                  // 🎨 LUXURY NAME SECTION - Premium magazine feel with glass depth
                  Positioned(
                    left: AppThemeKit.spacingMD + 4,
                    right: AppThemeKit.spacingMD + 4,
                    bottom: MediaQuery.of(context).padding.bottom + 110,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // 💎 Glass depth effect - very subtle (5-8% white blur feel)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            // Very subtle glass effect using gradient only (performance-safe)
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.white.withOpacity(0.06),
                                Colors.white.withOpacity(0.08),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.12),
                              width: 0.5,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Name - elegant serif feel, stronger presence
                              Text(
                                profile.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppThemeKit.headlineSmall.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 26,
                                  letterSpacing: 0.5,
                                  shadows: [
                                    // Subtle text shadow for premium readability
                                    Shadow(
                                      color: Colors.black.withOpacity(0.3),
                                      offset: const Offset(0, 1),
                                      blurRadius: 3,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              // Course + year - softer, lighter opacity
                              Text(
                                '${profile.branch} • ${profile.year}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppThemeKit.subtitle.copyWith(
                                  color: Colors.white.withOpacity(0.85),
                                  fontWeight: FontWeight.w300,
                                  fontSize: 15,
                                  letterSpacing: 0.2,
                                  shadows: [
                                    Shadow(
                                      color: Colors.black.withOpacity(0.2),
                                      offset: const Offset(0, 1),
                                      blurRadius: 2,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        // 2 interests chips - premium styling
                        if (profile.interests.isNotEmpty)
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: profile.interests.take(2).map((interest) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.18),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.25),
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  interest,
                                  style: AppThemeKit.caption.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w300,
                                    fontSize: 12,
                                    letterSpacing: 0.2,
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
          
          // 👉 PROFILE OPEN BUTTON - Premium floating feel with press animation
          Positioned(
            top: 16,
            right: 16,
            child: _PremiumTapButton(
              onTap: onProfileTap,
              child: Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.40),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withOpacity(0.20),
                    width: 0.6,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.open_in_full_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Premium tap button with soft press animation
class _PremiumTapButton extends StatefulWidget {
  const _PremiumTapButton({
    required this.onTap,
    required this.child,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  State<_PremiumTapButton> createState() => _PremiumTapButtonState();
}

class _PremiumTapButtonState extends State<_PremiumTapButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 120),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    _controller.forward();
  }

  void _handleTapUp(TapUpDetails details) {
    _controller.reverse();
    widget.onTap();
  }

  void _handleTapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: GestureDetector(
        onTapDown: _handleTapDown,
        onTapUp: _handleTapUp,
        onTapCancel: _handleTapCancel,
        child: widget.child,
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
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppUI.r28),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: isLeft
            ? [
                Icon(icon, color: iconColor, size: 30),
                const SizedBox(width: 14),
                Text(
                  label,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: iconColor,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    fontSize: 19,
                  ),
                ),
              ]
            : [
                Text(
                  label,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: iconColor,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    fontSize: 19,
                  ),
                ),
                const SizedBox(width: 14),
                Icon(icon, color: iconColor, size: 30),
              ],
      ),
    );
  }
}


