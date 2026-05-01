import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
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
import '../../features/music/services/audio_preload_manager.dart'; // ← NEW

/// Reusable swipe engine widget for Tinder-style card swiping
/// Handles like/pass actions, match detection, and popups
/// Works for both male and female users
class SwipeEngine extends StatefulWidget {
  const SwipeEngine({
    super.key,
    required this.profiles,
    required this.onProfileTap,
    required this.onSwipe,
    this.onSparkTap,
    this.title = 'Discover',
    this.subtitle = 'Swipe right to Like, left to Pass. Mutual matches unlock chat.',
  });

  final List<AmityProfile> profiles;
  final ValueChanged<AmityProfile> onProfileTap;
  final VoidCallback onSwipe;
  final VoidCallback? onSparkTap;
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

    // ── PRELOAD: Seed cache as soon as profiles are available ────────────────
    // Fire-and-forget — never blocks initState or the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _triggerPreload(0);
    });
  }

  @override
  void didUpdateWidget(SwipeEngine oldWidget) {
    super.didUpdateWidget(oldWidget);

    // ── PRELOAD: Re-seed if the profiles list is replaced (e.g. refresh) ────
    if (widget.profiles != oldWidget.profiles) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _triggerPreload(_currentIndex);
      });
    }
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

  // ── PRELOAD HELPER ─────────────────────────────────────────────────────────

  /// Schedules background preload for the next 2 profiles after [fromIndex].
  ///
  /// Converts each [AmityProfile] to a [music_model.ProfileMusic] exactly the
  /// same way as the playback path does, so the preload manager always stores
  /// data that is ready to hand straight to [GlobalAudioController].
  ///
  /// Fire-and-forget — never awaited, never blocks the UI frame.
  void _triggerPreload(int fromIndex) {
    if (widget.profiles.isEmpty) return;

    // Build a list of ProfileMusic from the raw profiles so the preload
    // manager receives typed data rather than raw AmityProfile objects.
    final List<music_model.ProfileMusic> musicProfiles = [];

    for (final profile in widget.profiles) {
      final music = _extractProfileMusic(profile);
      if (music != null) {
        musicProfiles.add(music);
      }
    }

    if (musicProfiles.isEmpty) return;

    // Clamp index to valid range.
    final safeIndex = fromIndex.clamp(0, musicProfiles.length - 1);

    // Fire-and-forget — AudioPreloadManager uses Future.microtask internally.
    AudioPreloadManager.instance.preloadProfiles(musicProfiles, safeIndex);
  }

  // ── MUSIC EXTRACTION (single source of truth) ─────────────────────────────

  /// Converts an [AmityProfile] to a [music_model.ProfileMusic].
  ///
  /// Extracted into its own method so both the preload path and the playback
  /// path use identical conversion logic — no drift between what is cached
  /// and what is played.
  music_model.ProfileMusic? _extractProfileMusic(AmityProfile profile) {
    try {
      Map<String, dynamic>? musicDataMap;

      final profileDynamic = profile as dynamic;
      if (profileDynamic.musicData != null &&
          profileDynamic.musicData is Map) {
        musicDataMap = Map<String, dynamic>.from(profileDynamic.musicData);
      } else if (profile.music != null) {
        musicDataMap = profile.music!.toMap();

        if (musicDataMap['addedAt'] != null) {
          if (musicDataMap['addedAt'] is Timestamp) {
            musicDataMap['addedAt'] =
                (musicDataMap['addedAt'] as Timestamp).toDate().toIso8601String();
          } else if (musicDataMap['addedAt'] is DateTime) {
            musicDataMap['addedAt'] =
                (musicDataMap['addedAt'] as DateTime).toIso8601String();
          }
        } else {
          musicDataMap['addedAt'] = DateTime.now().toIso8601String();
        }

        musicDataMap['imageUrl']   ??= '';
        musicDataMap['startMs']    ??= 0;
        musicDataMap['durationMs'] ??= 15000;
      }

      if (musicDataMap != null) {
        return music_model.ProfileMusic.fromMap(musicDataMap);
      }
    } catch (_) {
      // Silent — if conversion fails, preload is simply skipped for this profile.
    }
    return null;
  }

  // ── ACTION HANDLER ─────────────────────────────────────────────────────────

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

    debugPrint(
        '🎯 Handling ${liked ? 'LIKE' : 'PASS'} for ${profile.name} (${profile.id})');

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

    // ── PRELOAD: Seed the next window after every swipe ──────────────────────
    // Called after _currentIndex is already incremented so the preload window
    // is always anchored to the new visible card.
    _triggerPreload(_currentIndex);

    debugPrint('👤 Current UID: $currentUid');

    if (liked) {
      _processLikeInBackground(profile);
      widget.onSwipe();
    } else {
      debugPrint('🔥🔥🔥 PASS GESTURE DETECTED 🔥🔥🔥');
      debugPrint('📝 Attempting to write profileView for ${profile.name}');
      debugPrint('  → currentUid (viewer): $currentUid');
      debugPrint('  → profile.id (target): ${profile.id}');

      try {
        final docId = '${currentUid}_${profile.id}';
        debugPrint('📤 Writing to Firestore: profileViews/$docId');

        await FirebaseFirestore.instance
            .collection('profileViews')
            .doc(docId)
            .set({
          'viewerUid': currentUid,
          'targetUid': profile.id,
          'createdAt': FieldValue.serverTimestamp(),
          'source': 'pass',
        }, SetOptions(merge: true));

        debugPrint('✅✅✅ FIRESTORE WRITE SUCCESS ✅✅✅');
        debugPrint('  → Document: profileViews/$docId');
        debugPrint('  → viewerUid: $currentUid');
        debugPrint('  → targetUid: ${profile.id}');
        debugPrint('  → source: pass');
      } catch (e) {
        debugPrint('❌❌❌ PROFILE VIEW WRITE FAILED ❌❌❌');
        debugPrint('  → Error: $e');
        if (e is FirebaseException) {
          debugPrint('  → Firebase Error Code: ${e.code}');
          debugPrint('  → Firebase Error Message: ${e.message}');
        }
        debugPrint('  → Stack Trace: ${StackTrace.current}');
      }

      widget.onSwipe();
      socialState.pass(profile);
      debugPrint('🎯 Local state updated: passed ${profile.name}');
    }

    if (!liked && mounted) {
      setState(() => _isProcessingLike = false);
      debugPrint('🔄 UI state reset: _isProcessingLike = false');
    }
  }

  Future<void> _processLikeInBackground(AmityProfile profile) async {
    debugPrint('❤️ Processing like for ${profile.name}');

    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) {
      debugPrint(
          '❌ Cannot process like: FirebaseAuth not ready - currentUser is null');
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
            final currentUserPhotos = currentUserData?['photos'];
            final currentUserPhoto = currentUserPhotos is List &&
                    currentUserPhotos.isNotEmpty
                ? (currentUserPhotos.first?.toString() ?? '')
                : '';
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
                    AppNavigator.pop(context);
                    AppNavigator.pushNamed(
                      context,
                      AppRoutes.chatDetail,
                      arguments: ChatDetailArgs(profile: profile),
                    );
                  },
                  onContinueBrowsing: () => AppNavigator.pop(context),
                ),
              );
            } else {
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
                    AppNavigator.pop(context);
                    AppNavigator.pushNamed(
                      context,
                      AppRoutes.chatDetail,
                      arguments: ChatDetailArgs(profile: profile),
                    );
                  },
                  onContinueBrowsing: () => AppNavigator.pop(context),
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

  // ── BUILD ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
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

    // ── Autoplay: trigger when visible profile changes ─────────────────────
    if (activeProfile != null && _lastPlayedProfileId != activeProfile.id) {
      _lastPlayedProfileId = activeProfile.id;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        // Use the shared extractor — identical conversion to preload path.
        final music = _extractProfileMusic(activeProfile);

        // Pass allProfiles + currentIndex so GlobalAudioController can
        // trigger its own preload call (belt-and-suspenders approach).
        _audioController.onProfileVisible(
          activeProfile.id,
          music,
          allProfiles: widget.profiles
              .map(_extractProfileMusic)
              .whereType<music_model.ProfileMusic>()
              .toList(),
          currentIndex: _currentIndex,
        );
      });
    }

    // Stop audio when no profiles left
    if (!hasMore && _lastPlayedProfileId != null) {
      _lastPlayedProfileId = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _audioController.stop();
      });
    }

    return StreamBuilder<User?>(
      stream: _authService.authStateChanges,
      builder: (context, authSnapshot) {
        final isAuthReady =
            authSnapshot.hasData && authSnapshot.data != null;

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
                              scale: Tween<double>(begin: 0.97, end: 1.0)
                                  .animate(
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
                          behavior: HitTestBehavior.deferToChild,
                          background: _SwipeBackground(
                            icon: Icons.favorite_rounded,
                            label: 'Like',
                            alignment: Alignment.centerLeft,
                            color: theme.colorScheme.primary
                                .withValues(alpha: 10),
                            iconColor: theme.colorScheme.primary,
                          ),
                          secondaryBackground: _SwipeBackground(
                            icon: Icons.close_rounded,
                            label: 'Pass',
                            alignment: Alignment.centerRight,
                            color: theme.colorScheme.error
                                .withValues(alpha: 6),
                            iconColor: theme.colorScheme.error,
                          ),
                          onDismissed: (direction) async {
                            debugPrint('🔥 onDismissed CALLED');

                            // Stop audio immediately on swipe
                            await _audioController.stop();

                            debugPrint(
                              '🎯 Dismissible triggered: '
                              '${direction == DismissDirection.endToStart ? 'PASS' : 'LIKE'}',
                            );
                            try {
                              final liked =
                                  direction != DismissDirection.endToStart;
                              _handleAction(liked, activeProfile);
                            } catch (e) {
                              debugPrint('❌ Error in onDismissed: $e');
                              if (mounted) {
                                if (_currentIndex <
                                    widget.profiles.length - 1) {
                                  setState(() => _currentIndex++);
                                } else {
                                  setState(() =>
                                      _currentIndex = widget.profiles.length);
                                }
                              }
                            }
                          },
                          child: Stack(
                            children: [
                              // SWIPE CARD (gesture layer)
                              Positioned.fill(
                                child: _SwipeCard(
                                  profile: activeProfile,
                                  onProfileTap: () =>
                                      widget.onProfileTap(activeProfile),
                                ),
                              ),

                              // SPARK BUTTON (separate gesture layer ABOVE Dismissible)
                              if (widget.onSparkTap != null)
                                Positioned(
                                  top: 64,
                                  right: 16,
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(30),
                                      onTap: () {
                                        debugPrint("⚡ Spark tapped");
                                        widget.onSparkTap!();
                                      },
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
                                              offset: Offset(0, 3),
                                            ),
                                          ],
                                        ),
                                        child: Icon(
                                          Icons.auto_awesome_rounded,
                                          color: Colors.white,
                                          size: 18,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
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

// ── _SwipeCard, _PremiumTapButton, _SwipeBackground ───────────────────────────
// Unchanged from original — copied verbatim below.

class _SwipeCard extends StatelessWidget {
  const _SwipeCard({
    required this.profile,
    required this.onProfileTap,
  });

  final AmityProfile profile;
  final VoidCallback onProfileTap;

  static Widget _profileHeroFlightShuttleBuilder(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection flightDirection,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    final toHero = toHeroContext.widget as Hero;
    final fromHero = fromHeroContext.widget as Hero;
    final child =
        flightDirection == HeroFlightDirection.push ? toHero.child : fromHero.child;

    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeInOutCubicEmphasized,
      reverseCurve: Curves.easeInOutCubic,
    );

    return Material(
      color: Colors.transparent,
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.985, end: 1.0).animate(curved),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heroTag = 'profile-${profile.id}';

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
                Positioned.fill(
                  child: Hero(
                    tag: heroTag,
                    flightShuttleBuilder: _profileHeroFlightShuttleBuilder,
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
                FutureBuilder<bool>(
                  future: SharedPreferences.getInstance().then(
                      (prefs) => prefs.getBool('showOnlineStatus') ?? true),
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
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: (MediaQuery.sizeOf(context).height * 0.56 * 0.30)
                      .clamp(90, 160)
                      .toDouble(),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.25),
                          Colors.black.withOpacity(0.50),
                          Colors.black.withOpacity(0.70),
                        ],
                        stops: const [0.0, 0.4, 0.7, 1.0],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: AppThemeKit.spacingMD + 4,
                  right: AppThemeKit.spacingMD + 4,
                  bottom: MediaQuery.of(context).padding.bottom + 110,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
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
                            Text(
                              profile.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppThemeKit.headlineSmall(context).copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 26,
                                letterSpacing: 0.5,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withOpacity(0.3),
                                    offset: const Offset(0, 1),
                                    blurRadius: 3,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${profile.branch} • ${profile.year}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppThemeKit.subtitle(context).copyWith(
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
                      if (profile.interests.isNotEmpty)
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children:
                              profile.interests.take(2).map((interest) {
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
                                style: AppThemeKit.caption(context).copyWith(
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
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) => _controller.forward();
  void _handleTapUp(TapUpDetails details) {
    _controller.reverse();
    widget.onTap();
  }

  void _handleTapCancel() => _controller.reverse();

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