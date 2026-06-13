import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:flutter/services.dart';
import '../../music/data/models/profile_music_model.dart' as music_model;
import '../../music/services/audio_preload_manager.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:love_battle/features/chats/widgets/khat_modal_sheet.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/navigation/app_transitions.dart';
import '../../../core/state/social_state.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/enums/compatibility_tier.dart';
import '../../../features/chats/screens/chat_detail_screen.dart';
import '../../../features/boost/services/boost_service.dart';
import '../../../features/destiny/destiny_queue_service.dart';
import '../../../features/destiny/destiny_popup_screen.dart';
import '../../../features/matches/widgets/soulmate_popup.dart';
import '../../../features/premium/services/paywall_service.dart';
import '../../../features/profile/models/profile_model.dart';
import '../../../features/profile/screens/full_profile_screen.dart';
import '../../../features/soulmate/services/soulmate_guess_service.dart';
import '../../../features/soulmate/services/soulmate_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/chat_service.dart';
import '../../../shared/services/like_service.dart';
import '../../../shared/services/match_service.dart';
import '../../../shared/services/feed_memory_service.dart';
import '../../../shared/services/recommendation_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/services/algorithm_score_service.dart';
import '../../../shared/widgets/match_popup.dart';
import '../../../shared/widgets/card.dart';
import '../../../shared/widgets/amor_loader.dart';
import '../../../features/music/widgets/expandable_music_button.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.onDiscoverProfileVisible,
  });

  final void Function(
    AmityProfile? profile,
    List<AmityProfile> profiles,
    int currentIndex,
  )? onDiscoverProfileVisible;

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  final RecommendationService _recommendationService = RecommendationService();
  final SoulmateGuessService _guessService = SoulmateGuessService();
  final UserService _userService = UserService();
  final GlobalKey<ExpandableMusicButtonState> _musicButtonKey = GlobalKey();
  final GlobalKey<_FullScreenSwipeViewState> _swipeKey = GlobalKey();
  List<AmityProfile> _profiles = [];
  List<AmityProfile> _recommendedProfiles = [];
  bool _isLoading = true;
  bool _isFemale = false;
  String? _errorMessage;
  bool _gameAvailable = false;
  bool? _canSwipe; // null = checking, true = can swipe, false = blocked
  bool _eligibilityChecked = false; // Guard flag to prevent repeated eligibility checks
  bool _isPopupShowing = false; // Global popup lock to prevent overlap

  void reportCurrentProfileForPlayback() {
    _swipeKey.currentState?.reportProfileForPlayback();
  }

  @override
  void initState() {
    super.initState();
    _guessService.startSession();
    _checkVisibilityAndLoad();
    _markHomeAsSeen();
    _updateUserActivity();
    
    // Run soulmate eligibility check ONLY ONCE using Future.microtask
    // This ensures it runs after first frame render without blocking UI
    if (!_eligibilityChecked) {
      _eligibilityChecked = true;
      Future.microtask(() async {
        if (!mounted) return;
        await _checkGameAvailability();
      });
    }
  }

  /// Update user activity when app opens
  Future<void> _updateUserActivity() async {
    try {
      final authService = AuthService();
      final currentUid = authService.currentUser?.uid;
      if (currentUid != null) {
        final algoService = AlgorithmScoreService();
        await algoService.updateUserActivity(currentUid);
      }
    } catch (_) {
      // Fail-safe: silently ignore errors
    }
  }

  Future<void> _checkGameAvailability() async {
    try {
      final available = await _guessService.gameAvailable;
      if (mounted && _gameAvailable != available) {
        setState(() {
          _gameAvailable = available;
        });
      }
    } catch (_) {
      // Fail-safe: silently ignore errors
    }
  }

  /// Mark home_seen flag on first visit — only after onboarding is complete.
  Future<void> _markHomeAsSeen() async {
    try {
      final userService = UserService();
      final userData = await userService.getCurrentUserData();
      if (userData == null) return;

      if (UserService.resolveOnboardingStep(userData) !=
          OnboardingSteps.completed) {
        return;
      }

      final homeSeen = userData['home_seen'] ?? false;
      
      if (!homeSeen) {
        // First time seeing Home - set flags
        final userDoc = userService.currentUserDoc;
        if (userDoc != null) {
          await userDoc.set({
            'home_seen': true,
            
            'game_unlocked': true, // Unlock game after first Home visit
          }, SetOptions(merge: true));
          
          // DO NOT write soulmate count to Firestore - it's a derived, read-only UI value
          // Count is calculated on-the-fly using SoulmateGameAvailabilityService.getSoulmateCount()
        }
      }
      // DO NOT write soulmate count to Firestore - it's a derived, read-only UI value
    } catch (e) {
      // Fail-safe: silently ignore errors
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  /// Check user visibility settings before loading profiles
  Future<void> _checkVisibilityAndLoad() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _canSwipe = null;
    });

    try {
      final userData = await _userService.getCurrentUserData();
      final showInDiscover = userData?['showInDiscover'] ?? true;
      final profilePaused = userData?['profilePaused'] ?? false;

      // Check if user can swipe
      final canSwipe = showInDiscover == true && profilePaused == false;

      if (!canSwipe) {
        // User is hidden or paused - block swiping
        setState(() {
          _canSwipe = false;
          _isLoading = false;
          _profiles = [];
          _recommendedProfiles = [];
        });
        return;
      }

      // User can swipe - proceed with loading profiles
      setState(() {
        _canSwipe = true;
      });
      await _loadProfiles();
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
        _canSwipe = null;
      });
    }
  }

  Future<void> _loadProfiles() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final userData = await _userService.getCurrentUserData();
      final gender = userData?['gender']?.toString().toLowerCase() ?? '';

      final isFemale = gender == 'female';
      setState(() {
        _isFemale = isFemale;
      });
      if (isFemale) {
        final recommended = await _recommendationService.getRecommendedForFemale(limit: 6);
        final allProfiles = await _recommendationService.getAllVerifiedMales();

        final recommendedIds = recommended.map((p) => p.id).toSet();
        final others = allProfiles.where((p) => !recommendedIds.contains(p.id)).toList();
        final combined = [...recommended, ...others];
        final filtered = await FeedMemoryService.instance.applyFeedMemory(combined);

        setState(() {
          _recommendedProfiles =
              filtered.where((p) => recommendedIds.contains(p.id)).toList();
          _profiles =
              filtered.where((p) => !recommendedIds.contains(p.id)).toList();
          _isLoading = false;
        });
        
        // Check for destiny popup after profiles load
        Future.delayed(const Duration(seconds: 2), () {
          _checkAndShowDestinyPopup(recommended.isNotEmpty ? recommended : others);
        });
      } else {
        final profiles = await _recommendationService.getVerifiedFemales();
        final filtered = await FeedMemoryService.instance.applyFeedMemory(profiles);
        setState(() {
          _profiles = filtered;
          _isLoading = false;
        });
        
        // Check for destiny popup after profiles load
        Future.delayed(const Duration(seconds: 2), () {
          _checkAndShowDestinyPopup(profiles);
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  /// Check for destiny popup trigger
  ///
  /// Uses [SoulmateGuessService.isEligible] (same as Profile tab) for play
  /// eligibility, then [DestinyQueueService] to pick the next destiny profile.
  Future<void> _checkAndShowDestinyPopup(List<AmityProfile> profiles) async {
    if (!mounted) return;
    
    try {
      final canPlay = await SoulmateGuessService().isEligible();
      if (!canPlay) {
        return;
      }

      final destinyQueueService = DestinyQueueService();
      
      // Get next eligible profile from queue
      final eligibleData = await destinyQueueService.getNextEligibleProfile();
      if (eligibleData == null) {
        return;
      }
      
      final profile = eligibleData['profile'] as AmityProfile?;
      final tier = eligibleData['tier'] as CompatibilityTier?;
      
      if (profile == null || tier == null) {
        return;
      }
      
      if (!mounted) return;

      // Delay navigation slightly to avoid frame drops while current UI work settles.
      await Future.delayed(const Duration(milliseconds: 300));
      if (!mounted || _isPopupShowing) return;
      await WidgetsBinding.instance.endOfFrame;

      _isPopupShowing = true;
      try {
        await AppNavigator.pushRoute(
          context,
          AppTransitions.transparentModal(
            DestinyPopupScreen(
              tier: tier,
              profileId: profile.id,
            ),
          ),
        );
      } finally {
        _isPopupShowing = false;
      }
    } catch (_) {
      // Fail-safe: silently ignore errors
    }
  }

  void _openMyProfile(BuildContext context) {
    AppNavigator.pushNamed(context, AppRoutes.myProfile);
  }

  void _openPrivacyVisibility(BuildContext context) {
    AppNavigator.pushNamed(context, AppRoutes.privacyVisibility).then((_) {
      // Reload visibility check when returning from privacy settings
      if (mounted) {
        _checkVisibilityAndLoad();
      }
    });
  }

  void _openProfile(BuildContext context, AmityProfile profile) {
    AppNavigator.pushNamed(
      context,
      AppRoutes.profile,
      arguments: FullProfileArgs(profile: profile),
    );
  }

  Future<void> _openSparkFromTop() async {
    final hasProfiles = _isFemale
        ? (_recommendedProfiles.isNotEmpty || _profiles.isNotEmpty)
        : _profiles.isNotEmpty;
    if (!hasProfiles) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No profile available")),
      );
      return;
    }

    final profile = _swipeKey.currentState?.activeProfile;
    if (profile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please wait a moment")),
      );
      return;
    }

    final message = await showKhatComposeModal(
      context,
      recipientName: profile.name,
      recipientPhotoUrl: profile.primaryPhotoUrl,
    );

    if (message == null || message.isEmpty) return;

    

    final success = await ChatService().sendMessage(
      profile.id,
      message,
      context: context,
      isSpark: true,
    );

    if (!success) {
      
      return;
    
    }
    _swipeKey.currentState?.triggerLikeFromOutside();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Khat sent to ${profile.name} 💌'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleSparkSend(
    BuildContext context,
    TextEditingController controller,
  ) async {
    final canSend = await ChatService().canSendSpark();

    if (!canSend) {
      await PaywallService.instance.showForDirectMessage();
      return;
    }

    Navigator.pop(context, controller.text.trim());
  }

  Widget _buildPremiumMyProfileAvatar({required VoidCallback onTap}) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _userService.getCurrentUserData(),
      builder: (context, snapshot) {
        final data = snapshot.data;
        final photosDynamic = data?['photos'];
        final photos = photosDynamic is List
            ? photosDynamic.map((e) => e?.toString() ?? '').where((s) => s.trim().isNotEmpty).toList()
            : const <String>[];
        final photoUrl = photos.isNotEmpty ? photos.first.trim() : null;

        return _PressScale(
          onTap: onTap,
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [
                BoxShadow(
                  color: context.colors.textPrimary.withOpacity(0.18),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
              image: photoUrl != null
                  ? DecorationImage(
                      image: NetworkImage(photoUrl),
                      fit: BoxFit.cover,
                    )
                  : null,
              color: context.colors.surface,
            ),
            child: photoUrl == null
                ? const Icon(Icons.person, color: Colors.pink, size: 20)
                : null,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // Main content layer (cards/status views)
          if (_isLoading)
            const Center(
              child: AmorLoader(fullScreen: true),
            )
          else if (_canSwipe == false)
            // Profile is hidden or paused - show blocked message
            _VisibilityBlockedView(
              onEnableDiscover: () => _openPrivacyVisibility(context),
            )
          else if (_errorMessage != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Error loading profiles',
                      style: AppThemeKit.bodyMedium(context).copyWith(
                        color: context.colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _AmorButton(
                      onPressed: _checkVisibilityAndLoad,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          else
            Positioned.fill(
              child: _FullScreenSwipeView(
                key: _swipeKey,
                profiles: _isFemale
                    ? [..._recommendedProfiles, ..._profiles]
                    : _profiles,
                onProfileTap: (profile) => _openProfile(context, profile),
                onSwipe: () {
                  // Swipe action - do not trigger eligibility check here
                  // Eligibility check runs only once in initState
                },
                musicButtonKey: _musicButtonKey,
                isPopupShowing: () => _isPopupShowing,
                setPopupShowing: (value) => _isPopupShowing = value,
                onSparkTap: _openSparkFromTop,
                onDiscoverProfileVisible: widget.onDiscoverProfileVisible,
              ),
            ),

          // Always-fixed header layer.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF050507).withOpacity(0.25),
                    Colors.transparent,
                  ],
                ),
              ),
              child: SafeArea(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [
                            Color(0xFFFF6FA5),
                            Color(0xFFE056A0),
                            Color(0xFFB06AF3),
                            Color(0xFF7C4DFF),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ).createShader(bounds),
                        child: const Text(
                          'meU',
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Floating mute/unmute button - fixed on Discover screen
          Positioned(
            right: 14,
            bottom: 10,
            child: ExpandableMusicButton(
              key: _musicButtonKey,
              inline: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _PressScale extends StatefulWidget {
  const _PressScale({
    required this.child,
    required this.onTap,
  });

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Full-screen swipe card view with Bumble-like design
class _FullScreenSwipeView extends StatefulWidget {
  const _FullScreenSwipeView({
    super.key,
    required this.profiles,
    required this.onProfileTap,
    required this.onSwipe,
    required this.musicButtonKey,
    required this.isPopupShowing,
    required this.setPopupShowing,
    required this.onSparkTap,
    this.onDiscoverProfileVisible,
  });

  final List<AmityProfile> profiles;
  final ValueChanged<AmityProfile> onProfileTap;
  final VoidCallback onSwipe;
  final GlobalKey<ExpandableMusicButtonState> musicButtonKey;
  final bool Function() isPopupShowing;
  final ValueChanged<bool> setPopupShowing;
  final Future Function()? onSparkTap;
  final void Function(
    AmityProfile? profile,
    List<AmityProfile> profiles,
    int currentIndex,
  )? onDiscoverProfileVisible;

  @override
  State<_FullScreenSwipeView> createState() => _FullScreenSwipeViewState();
}

class _FullScreenSwipeViewState extends State<_FullScreenSwipeView>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  AmityProfile? _currentProfile;
  AmityProfile? _nextProfile;
  AmityProfile? get activeProfile => _currentProfile;
  final LikeService _likeService = LikeService();
  final MatchService _matchService = MatchService();
  final UserService _userService = UserService();
  final AuthService _authService = AuthService();
  bool _isProcessingLike = false;
  final Set<String> _processedProfiles = {};
  final ValueNotifier<double> _scrollProgress = ValueNotifier(0.0);
  String? _lastMusicProfileId;
  double _dragX = 0;
  late final AnimationController _controller;
  late Animation<double> _animation;
  bool _showLike = false;
  bool _showPass = false;
  bool _isAnimatingSwipe = false;
  String? _lastBoostImpressionProfileId;

  static const double _swipeThreshold = 110;
  static const double _flyOutDistance = 520;

  AmityProfile? _profileAt(int index) {
    if (index < 0 || index >= widget.profiles.length) return null;
    return widget.profiles[index];
  }

  void triggerLikeFromOutside() {
    final profile = _currentProfile;
    if (profile == null) return;

    _triggerButtonSwipe(true, profile);
  }

  void _maybeTrackBoostImpressionForTopCard() {
    final top = _currentProfile;

    if (top == null) {
      _lastBoostImpressionProfileId = null;
      return;
    }

    // Use SAME identity everywhere
    final trackingId = top.uid;

    if (trackingId.isEmpty) {
      debugPrint('[BoostTrack] EMPTY trackingId');
      return;
    }

    if (trackingId == _lastBoostImpressionProfileId) {
      debugPrint('[BoostTrack] Duplicate impression prevented');
      return;
    }

    _lastBoostImpressionProfileId = trackingId;

    debugPrint(
      '[BoostTrack] TRACKING IMPRESSION for uid=$trackingId',
    );

    BoostService.instance
        .trackBoostImpression(trackingId)
        .catchError((e) {
      debugPrint('[BoostTrack] ERROR: $e');
    });
  }

  void reportProfileForPlayback() {
    _notifyDiscoverProfileVisible();
  }

  void _notifyDiscoverProfileVisible() {
    if (kDebugMode) {
      debugPrint(
        '[MusicTrace] _FullScreenSwipeView._notifyDiscoverProfileVisible '
        'profileId=${_currentProfile?.id} index=$_currentIndex '
        'hasCallback=${widget.onDiscoverProfileVisible != null}',
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (kDebugMode) {
        debugPrint(
          '[MusicTrace] _FullScreenSwipeView postFrame callback '
          'profileId=${_currentProfile?.id} index=$_currentIndex',
        );
      }
      AudioPreloadManager.instance.preloadDiscoverDeck(
        widget.profiles,
        _currentIndex,
      );

      widget.onDiscoverProfileVisible?.call(
        _currentProfile,
        widget.profiles,
        _currentIndex,
      );
    });
  }

  void _syncProfileWindow() {
    if (widget.profiles.isEmpty || _currentIndex >= widget.profiles.length) {
      _currentProfile = null;
      _nextProfile = null;
      _maybeTrackBoostImpressionForTopCard();
      _notifyDiscoverProfileVisible();
      return;
    }

    _currentProfile = _profileAt(_currentIndex);
    _nextProfile = _profileAt(_currentIndex + 1);
    _maybeTrackBoostImpressionForTopCard();
    _notifyDiscoverProfileVisible();
  }

  @override
  void initState() {
    super.initState();
    _syncProfileWindow();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _animation = AlwaysStoppedAnimation<double>(_dragX);
    _controller.addListener(() {
      if (!mounted) return;
      setState(() {
        _dragX = _animation.value;
      });
    });
  }

  @override
  void didUpdateWidget(covariant _FullScreenSwipeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profiles != widget.profiles) {
      if (_currentIndex > widget.profiles.length) {
        _currentIndex = widget.profiles.length;
      }
      _syncProfileWindow();
    }
  }

  Future<void> _handleAction(bool liked, AmityProfile profile) async {
    if (!mounted || _isProcessingLike || _processedProfiles.contains(profile.id)) {
      return;
    }

    _processedProfiles.add(profile.id);
    if (liked) {
      setState(() => _isProcessingLike = true);
    }

    setState(() {
      if (_nextProfile != null) {
        _currentIndex++;
        _currentProfile = _nextProfile;
        _nextProfile = _profileAt(_currentIndex + 1);
      } else {
        _currentIndex = widget.profiles.length;
        _currentProfile = null;
        _nextProfile = null;
      }
    });
    _scrollProgress.value = 0.0; // Reset scroll progress for new profile

    _maybeTrackBoostImpressionForTopCard();
    _notifyDiscoverProfileVisible();

    widget.onSwipe();

    if (liked) {
      _processLikeInBackground(profile);
    } else {
      socialState.pass(profile);
      FeedMemoryService.instance.recordPass(profile.id).catchError((_) {});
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

              if (widget.isPopupShowing()) return;
              widget.setPopupShowing(true);
              try {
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
                    onContinueBrowsing: () {
                      AppNavigator.pop(context);
                    },
                  ),
                );
              } finally {
                widget.setPopupShowing(false);
              }
            } else {
              if (widget.isPopupShowing()) return;
              widget.setPopupShowing(true);
              try {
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
                    onContinueBrowsing: () {
                      AppNavigator.pop(context);
                    },
                  ),
                );
              } finally {
                widget.setPopupShowing(false);
              }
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
  void dispose() {
    _controller.dispose();
    _scrollProgress.dispose();
    super.dispose();
  }

  void _showOverlay(bool liked) {
    setState(() {
      _showLike = liked;
      _showPass = !liked;
    });
    Future.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      setState(() {
        _showLike = false;
        _showPass = false;
      });
    });
  }

  Future<void> _animateTo(double targetX, {VoidCallback? onComplete}) async {
    _animation = Tween<double>(
      begin: _dragX,
      end: targetX,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutExpo,
      ),
    );
    _controller.reset();
    await _controller.forward(from: 0);
    if (!mounted) return;
    onComplete?.call();
  }

  Future<void> _onPanEnd(
      AmityProfile activeProfile, DragEndDetails details) async {
    if (_isAnimatingSwipe) return;
    final velocity = details.velocity.pixelsPerSecond.dx;
    final shouldSwipe = _dragX.abs() > _swipeThreshold || velocity.abs() > 800;
    HapticFeedback.mediumImpact();
    if (!shouldSwipe) {
      _isAnimatingSwipe = true;
      await _animateTo(0);
      _isAnimatingSwipe = false;
      return;
    }

    final liked = _dragX > 0;
    _isAnimatingSwipe = true;
    _showOverlay(liked);
    final dynamicDistance = (_flyOutDistance + (velocity.abs() * 0.15))
        .clamp(_flyOutDistance, 900)
        .toDouble();
    final targetX = liked ? dynamicDistance : -dynamicDistance;
    _dragX += velocity * 0.08;
    await _animateTo(targetX);
    if (!mounted) return;
    _handleAction(liked, activeProfile);
    setState(() {
      _dragX = 0;
    });
    _animation = AlwaysStoppedAnimation<double>(_dragX);
    _isAnimatingSwipe = false;
  }

  Future<void> _triggerButtonSwipe(bool liked, AmityProfile activeProfile) async {
    if (_isAnimatingSwipe) return;
    _isAnimatingSwipe = true;
    _showOverlay(liked);
    final targetX = liked ? _flyOutDistance : -_flyOutDistance;
    await _animateTo(targetX);
    if (!mounted) return;
    _handleAction(liked, activeProfile);
    setState(() {
      _dragX = 0;
    });
    _animation = AlwaysStoppedAnimation<double>(_dragX);
    _isAnimatingSwipe = false;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.profiles.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.people_outline_rounded,
                size: 64,
                color: context.colors.textSecondary,
              ),
              const SizedBox(height: 24),
              Text(
                'Profiles will appear here once verified.',
                textAlign: TextAlign.center,
                style: AppThemeKit.bodyMedium(context).copyWith(
                  color: context.colors.textSecondary,
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final AmityProfile? activeProfile = _currentProfile;
    final hasMore = activeProfile != null;

    // Trigger ExpandableMusicButton only when the visible profile changes and
    // the profile actually has music. Post-frame avoids build conflicts.
    if (activeProfile != null &&
        activeProfile.music != null &&
        _lastMusicProfileId != activeProfile.id) {
      _lastMusicProfileId = activeProfile.id;
      final rawMusic = activeProfile.music!;
      final profileMusic = music_model.ProfileMusic(
        trackId: rawMusic.trackId,
        title: rawMusic.title,
        artist: rawMusic.artist,
        previewUrl: rawMusic.previewUrl,
        imageUrl: rawMusic.imageUrl ?? '',
        startMs: rawMusic.startMs ?? 0,
        durationMs: rawMusic.durationMs,
        addedAt: (rawMusic.addedAt ?? DateTime.now()).toIso8601String(),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.musicButtonKey.currentState?.showMusic(profileMusic);
      });
    }

    final tilt = (_dragX / 380).clamp(-0.25, 0.25);
    final scale = (1 - (_dragX.abs() / 1000)).clamp(0.96, 1.0);
    final sharedTransform = Matrix4.identity()
      ..translate(_dragX)
      ..rotateZ(tilt)
      ..scale(scale);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final dragPercent = (_dragX.abs() / screenWidth).clamp(0.0, 1.0);
    final nextCardScale = 0.95 + (0.05 * dragPercent);
    final nextCardOpacity = 0.85 + (0.15 * dragPercent);

    return hasMore
        ? Stack(
            children: [
              IgnorePointer(
                child: Transform.scale(
                  scale: nextCardScale,
                  child: Opacity(
                    opacity: nextCardOpacity,
                    child: Container(
                      key: ValueKey('stacked-${_nextProfile?.id ?? activeProfile.id}'),
                      child: PremiumProfileCard(
                        profile: _nextProfile ?? activeProfile,
                        onScrollProgress: (_) {},
                      ),
                    ),
                  ),
                ),
              ),

              // Swipeable profile card - content-driven, scrollable
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onPanUpdate: (details) {
                  if (_isAnimatingSwipe) return;
                  setState(() {
                    if (details.delta.dx.abs() > 2) {
                      _dragX += details.delta.dx * 0.85;
                    }
                  });
                },
                onPanEnd: (details) => _onPanEnd(activeProfile, details),
                child: Transform(
                  alignment: Alignment.center,
                  transform: sharedTransform,
                  child: Container(
                    key: ValueKey(activeProfile.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      curve: Curves.easeOut,
                      decoration: BoxDecoration(
                        boxShadow: [
                          BoxShadow(
                            color: context.colors.textPrimary.withOpacity(
                              (0.08 + (_dragX.abs() / 2000)).clamp(0.08, 0.18),
                            ),
                            blurRadius: 20 + (_dragX.abs() / 20),
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          PremiumProfileCard(
                            profile: activeProfile,
                            onScrollProgress: (progress) {
                              _scrollProgress.value = progress;
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              Transform(
                alignment: Alignment.center,
                transform: sharedTransform,
                child: Align(
                  alignment: Alignment.topRight,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 60, right: 28),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          debugPrint("💌 Khat/Spark tapped");
                          if (!_isAnimatingSwipe && widget.onSparkTap != null) {
                            widget.onSparkTap!();
                          }
                        },
                        child: Container(
                          width: 78,  // Kept exact standard size footprint matching your layout scale
                          height: 78,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFFAAA6).withValues(alpha: 0.45),
                                blurRadius: 14,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          // CRITICAL: Set padding to zero so your PNG covers the entire button space completely
                          padding: EdgeInsets.zero,
                          child: ClipOval(
                            child: Image.asset(
                              'assets/images/dove_khat.png',
                              fit: BoxFit.cover, // Forces the PNG to stretch fully to fill the 52x52 circle boundary
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeOutCubic,
                      opacity: (_showLike || _showPass) ? 1 : 0,
                      child: Center(
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Glow layer
                            if (_showLike)
                              TweenAnimationBuilder<double>(
                                duration: const Duration(milliseconds: 500),
                                tween: Tween(begin: 0.0, end: 1.0),
                                builder: (context, value, child) {
                                  return Container(
                                    width: 140 * value,
                                    height: 140 * value,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: const Color(
                                        0xFFDCC6FF,
                                      ).withOpacity(0.20 * (1 - value)),
                                    ),
                                  );
                                },
                              ),
                            // Heart pulse
                            if (_showLike)
                              TweenAnimationBuilder<double>(
                                duration: const Duration(milliseconds: 450),
                                curve: Curves.easeOutBack,
                                tween: Tween(begin: 0.6, end: 1.2),
                                builder: (context, scale, child) {
                                  return Transform.scale(
                                    scale: scale,
                                    child: child,
                                  );
                                },
                                child: ShaderMask(
                                  shaderCallback: (bounds) =>
                                      const LinearGradient(
                                        colors: [
                                          Color(0xFFE8AFCF),
                                          Color(0xFFDCC6FF),
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ).createShader(bounds),
                                  child: const Icon(
                                    Icons.favorite,
                                    color: Colors.white,
                                    size: 72,
                                  ),
                                ),
                              ),

                            // Pass (keep simple but clean)
                            if (_showPass)
                              TweenAnimationBuilder<double>(
                                duration: const Duration(milliseconds: 400),
                                curve: Curves.easeOutCubic,
                                tween: Tween(begin: 0.8, end: 1.0),
                                builder: (context, scale, child) {
                                  return Transform.scale(
                                    scale: scale,
                                    child: child,
                                  );
                                },
                                child: const Icon(
                                  Icons.close,
                                  color: Colors.grey,
                                  size: 64,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Action buttons - floating buttons only, no background panel
              // Appear after scrolling through content
              ValueListenableBuilder<double>(
                valueListenable: _scrollProgress,
                builder: (context, progress, child) {
                  if (progress < 0.75) return const SizedBox.shrink();

                  return Positioned(
                    bottom: 48,
                    left: 0,
                    right: 0,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: 0.0,
                        end: ((progress - 0.75) / 0.25).clamp(0.0, 1.0),
                      ),
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      builder: (context, opacity, child) {
                        return Opacity(
                          opacity: opacity,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _ActionButton(
                                icon: Icons.close_rounded,
                                color: context.colors.textSecondary,
                                onTap: () =>
                                    _triggerButtonSwipe(false, activeProfile),
                              ),
                              const SizedBox(width: 24),
                              _ActionButton(
                                icon: Icons.favorite_rounded,
                                color: context.colors.primary,
                                onTap: () =>
                                    _triggerButtonSwipe(true, activeProfile),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  );
                },
              ),

            ],
          )
        : Center(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.favorite_border_rounded,
                    size: 64,
                    color: context.colors.textSecondary,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    "You've seen all profiles for now.\nNew drops arrive soon.",
                    textAlign: TextAlign.center,
                    style: AppThemeKit.bodyMedium(context).copyWith(
                      color: context.colors.textSecondary,
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          );
  }
}

/// Floating action button for like/pass actions - AMOR Design System v1
class _ActionButton extends StatefulWidget {
  const _ActionButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _scaleController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 100),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.975).animate(
      CurvedAnimation(
        parent: _scaleController,
        curve: Curves.easeOut,
      ),
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    _scaleController.forward();
  }

  void _handleTapUp(TapUpDetails details) {
    _scaleController.reverse();
    widget.onTap();
  }

  void _handleTapCancel() {
    _scaleController.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: context.colors.surface,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: context.colors.primary.withValues(alpha: 0.12),
              blurRadius: 16,
              offset: const Offset(0, 4),
              spreadRadius: -1,
            ),
            BoxShadow(
              color: context.colors.textPrimary.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: GestureDetector(
            onTapDown: _handleTapDown,
            onTapUp: _handleTapUp,
            onTapCancel: _handleTapCancel,
            child: Icon(
              widget.icon,
              color: widget.color,
              size: 30,
            ),
          ),
        ),
      ),
    );
  }
}

/// Visibility blocked view - shown when profile is hidden or paused
class _VisibilityBlockedView extends StatelessWidget {
  const _VisibilityBlockedView({
    required this.onEnableDiscover,
  });

  final VoidCallback onEnableDiscover;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Soft icon
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: context.colors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.visibility_off_rounded,
                size: 48,
                color: context.colors.primary,
              ),
            ),
            const SizedBox(height: 32),
            // Message
            Text(
              'Your profile is hidden.\nTurn on visibility to start matching.',
              textAlign: TextAlign.center,
              style: AppThemeKit.bodyMedium(context).copyWith(
                color: context.colors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 40),
            // Enable Discover button
            _AmorButton(
              onPressed: onEnableDiscover,
              child: const Text('Enable Discover'),
            ),
          ],
        ),
      ),
    );
  }
}

/// AMOR Design System v1 Button Component
class _AmorButton extends StatefulWidget {
  const _AmorButton({
    required this.onPressed,
    required this.child,
  });

  final VoidCallback onPressed;
  final Widget child;

  @override
  State<_AmorButton> createState() => _AmorButtonState();
}

class _AmorButtonState extends State<_AmorButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _scaleController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 120),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(
        parent: _scaleController,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    _scaleController.forward();
  }

  void _handleTapUp(TapUpDetails details) {
    _scaleController.reverse();
    widget.onPressed();
  }

  void _handleTapCancel() {
    _scaleController.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 42),
        decoration: BoxDecoration(
          color: context.colors.primary,
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: context.colors.primary.withValues(alpha: 0.20),
              blurRadius: 28,
              offset: const Offset(0, 8),
              spreadRadius: -2,
            ),
            BoxShadow(
              color: context.colors.textPrimary.withValues(alpha: 0.08),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: GestureDetector(
            onTapDown: _handleTapDown,
            onTapUp: _handleTapUp,
            onTapCancel: _handleTapCancel,
            child: Center(
              child: DefaultTextStyle(
                style: AppThemeKit.bodyMedium(context).copyWith(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The programmatic vector design drawing the exact dove shape and love envelope
class _KhatDovePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paintWhite = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final paintHeartRed = Paint()
      ..color = const Color(0xFFFF4D6D) // Vibrant red accent for the tiny heart stamp
      ..style = PaintingStyle.fill;

    // ─── 1. DRAW DOVE BODY & WINGS ───
    final dovePath = Path();
    dovePath.moveTo(size.width * 0.25, size.height * 0.62);
    
    dovePath.cubicTo(
      size.width * 0.28, size.height * 0.40,
      size.width * 0.40, size.height * 0.25,
      size.width * 0.48, size.height * 0.28,
    );
    dovePath.cubicTo(
      size.width * 0.45, size.height * 0.38,
      size.width * 0.42, size.height * 0.48,
      size.width * 0.52, size.height * 0.48,
    );
    dovePath.cubicTo(
      size.width * 0.60, size.height * 0.45,
      size.width * 0.66, size.height * 0.48,
      size.width * 0.72, size.height * 0.52,
    );
    dovePath.cubicTo(
      size.width * 0.62, size.height * 0.64,
      size.width * 0.48, size.height * 0.75,
      size.width * 0.35, size.height * 0.72,
    );
    
    // Smoothly close the path back to the starting point
    dovePath.cubicTo(
      size.width * 0.28, size.height * 0.71,
      size.width * 0.23, size.height * 0.68,
      size.width * 0.25, size.height * 0.62,
    );
    
    canvas.drawPath(dovePath, paintWhite);

    // ─── 2. DRAW THE KHAT / ENVELOPE CARD ───
    final envelopePath = Path();
    final double envLeft = size.width * 0.66;
    final double envTop = size.height * 0.44;
    final double envRight = size.width * 0.86;
    final double envBottom = size.height * 0.58;

    envelopePath.moveTo(envLeft, envTop);
    envelopePath.lineTo(envRight, envTop);
    envelopePath.lineTo(envRight, envBottom);
    envelopePath.lineTo(envLeft, envBottom);
    envelopePath.close();
    canvas.drawPath(envelopePath, paintWhite);

    // Subtle dark fold line on the card envelope for extra detail
    final flapPaint = Paint()
      ..color = const Color(0xFFE6D5FF).withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;

    canvas.drawLine(Offset(envLeft, envTop), Offset((envLeft + envRight) / 2, (envTop + envBottom) / 2), flapPaint);
    canvas.drawLine(Offset(envRight, envTop), Offset((envLeft + envRight) / 2, (envTop + envBottom) / 2), flapPaint);

    // ─── 3. DRAW MINI HEART BADGE ON THE ENVELOPE ───
    final heartPath = Path();
    final double hx = (envLeft + envRight) / 2;
    final double hy = ((envTop + envBottom) / 2) + 1;
    
    heartPath.moveTo(hx, hy + 2);
    heartPath.cubicTo(hx - 2.5, hy - 1.8, hx - 4, hy, hx, hy + 4.5);
    heartPath.cubicTo(hx + 4, hy, hx + 2.5, hy - 1.8, hx, hy + 2);
    canvas.drawPath(heartPath, paintHeartRed);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}