import 'dart:async';
import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_text.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/data/dummy_data.dart';
import '../../../core/state/social_state.dart';
import '../../../core/state/user_state.dart';
import '../../../shared/services/recommendation_service.dart';
import '../../../shared/services/like_service.dart';
import '../../../shared/services/match_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/match_popup.dart';
import '../../profile/models/profile_model.dart';
import '../../profile/screens/full_profile_screen.dart';
import '../../chats/screens/chat_detail_screen.dart';
import '../../soulmate/services/soulmate_service.dart';
import '../../soulmate/services/soulmate_guess_service.dart';
import '../../soulmate/widgets/soulmate_game_card.dart';
import '../../matches/widgets/soulmate_popup.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.gender});

  final String gender;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final RecommendationService _recommendationService = RecommendationService();
  final SoulmateGuessService _guessService = SoulmateGuessService();
  List<AmityProfile> _profiles = [];
  List<AmityProfile> _recommendedProfiles = [];
  bool _isLoading = true;
  String? _errorMessage;
  bool _showGameCard = false;
  Timer? _gameCheckTimer;

  bool get _isFemale => widget.gender.toLowerCase() == 'female';

  String get _formattedGender {
    if (widget.gender.isEmpty) return 'Unknown';
    final lower = widget.gender.toLowerCase();
    return '${lower[0].toUpperCase()}${lower.substring(1)}';
  }

  @override
  void initState() {
    super.initState();
    // Initialize guess game session
    _guessService.startSession();
    _loadProfiles();
    _checkGameEligibility();
    
    // Check eligibility periodically (every 30 seconds) to catch browse threshold
    _gameCheckTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _checkGameEligibility();
    });
  }

  @override
  void dispose() {
    _gameCheckTimer?.cancel();
    super.dispose();
  }

  /// Check if game card should be shown
  Future<void> _checkGameEligibility() async {
    try {
      final isEligible = await _guessService.isEligible();
      if (mounted) {
        setState(() {
          _showGameCard = isEligible;
        });
      }
    } catch (e) {
      // Fail-safe: don't show game card on error
      if (mounted) {
        setState(() {
          _showGameCard = false;
        });
      }
    }
  }

  /// Handle game card play action
  void _handlePlayGame() {
    Navigator.pushNamed(context, AppRoutes.soulmateGuessGame);
    // Hide card after navigation
    if (mounted) {
      setState(() {
        _showGameCard = false;
      });
    }
  }

  /// Handle game card dismiss
  void _handleGameCardDismiss() {
    if (mounted) {
      setState(() {
        _showGameCard = false;
      });
    }
  }

  Future<void> _loadProfiles() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (_isFemale) {
        // Female users: Get recommended (6) and all verified males
        final recommended = await _recommendationService.getRecommendedForFemale(limit: 6);
        final allProfiles = await _recommendationService.getAllVerifiedMales();
        
        // Remove recommended from all profiles
        final recommendedIds = recommended.map((p) => p.id).toSet();
        final others = allProfiles.where((p) => !recommendedIds.contains(p.id)).toList();
        
        setState(() {
          _recommendedProfiles = recommended;
          _profiles = others;
          _isLoading = false;
        });
      } else {
        // Male users: Get verified females for swipe feed
        final profiles = await _recommendationService.getVerifiedFemales();
        setState(() {
          _profiles = profiles;
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
        // Fallback to dummy data on error
        _profiles = _isFemale ? kMaleProfiles : kFemaleProfiles;
        _recommendedProfiles = _isFemale 
            ? kMaleProfiles.where((p) => p.isRecommended).toList()
            : [];
      });
    }
  }

  void _openMyProfile(BuildContext context) {
    Navigator.pushNamed(context, AppRoutes.myProfile);
  }

  void _openProfile(BuildContext context, AmityProfile profile) {
    Navigator.pushNamed(
      context,
      AppRoutes.profile,
      arguments: FullProfileArgs(profile: profile),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppText.home),
        centerTitle: true,
        actions: [
          ValueListenableBuilder<AmityProfile>(
            valueListenable: userProfileNotifier,
            builder: (context, profile, _) {
              final avatarUrl = profile.primaryPhotoUrl.trim();
              return Padding(
                padding: const EdgeInsets.only(right: 16),
                child: InkWell(
                  onTap: () => _openMyProfile(context),
                  borderRadius: BorderRadius.circular(24),
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.primaryLight,
                    backgroundImage:
                        avatarUrl.isEmpty ? null : NetworkImage(avatarUrl),
                    child:
                        avatarUrl.isEmpty ? const Icon(Icons.person) : null,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ValueListenableBuilder<AmityProfile>(
                      valueListenable: userProfileNotifier,
                      builder: (context, profile, _) {
                        final avatarUrl = profile.primaryPhotoUrl.trim();
                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(AppUI.r24),
                            border: Border.all(color: theme.colorScheme.outlineVariant),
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
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: () => _openMyProfile(context),
                                child: CircleAvatar(
                                  radius: 26,
                                  backgroundColor: AppColors.primaryLight,
                                  backgroundImage: avatarUrl.isEmpty
                                      ? null
                                      : NetworkImage(avatarUrl),
                                  child: avatarUrl.isEmpty
                                      ? const Icon(Icons.person)
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      profile.name.isNotEmpty
                                          ? profile.name
                                          : 'Your profile',
                                      style:
                                          theme.textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${profile.branch} • ${profile.year}',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primary.withValues(alpha: 14),
                                  borderRadius: BorderRadius.circular(AppUI.r16),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _isFemale ? Icons.female : Icons.male,
                                      size: 16,
                                      color: theme.colorScheme.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      _formattedGender,
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        color: theme.colorScheme.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Amor · Amity University',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Hi $_formattedGender,',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isFemale
                          ? 'Browse verified Amity profiles curated just for you.'
                          : 'Swipe through verified Amity profiles. Chat unlocks after a mutual match.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Soulmate Guess Game card (only shows when conditions are met)
                    if (_showGameCard)
                      SoulmateGameCard(
                        onPlay: _handlePlayGame,
                        onDismiss: _handleGameCardDismiss,
                      ),
                    if (_isLoading)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32.0),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (_errorMessage != null)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32.0),
                          child: Column(
                            children: [
                              Text(
                                'Error loading profiles',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: _loadProfiles,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else if (_isFemale)
                      _FemaleHomeSection(
                        recommendedProfiles: _recommendedProfiles,
                        allProfiles: _profiles,
                        onProfileTap: (profile) {
                          // Track browse for female users (viewing profile counts as browse)
                          _guessService.recordBrowse();
                          _checkGameEligibility();
                          _openProfile(context, profile);
                        },
                      )
                    else
                      _MaleHomeSection(
                        profiles: _profiles,
                        onProfileTap: (profile) => _openProfile(context, profile),
                        onSwipe: () {
                          // Track browse and recheck game eligibility
                          _guessService.recordBrowse();
                          _checkGameEligibility();
                        },
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FemaleHomeSection extends StatelessWidget {
  const _FemaleHomeSection({
    required this.recommendedProfiles,
    required this.allProfiles,
    required this.onProfileTap,
  });

  final List<AmityProfile> recommendedProfiles;
  final List<AmityProfile> allProfiles;
  final ValueChanged<AmityProfile> onProfileTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Recommended for you',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Handpicked Amity men based on early-interest signals.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        _HorizontalProfilesList(
          profiles: recommendedProfiles,
          onProfileTap: onProfileTap,
        ),
        const SizedBox(height: 24),
        Text(
          'View More',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Browse all other verified Amity male profiles.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        _ProfilesGrid(
          profiles: allProfiles,
          onProfileTap: onProfileTap,
        ),
      ],
    );
  }
}

class _HorizontalProfilesList extends StatelessWidget {
  const _HorizontalProfilesList({
    required this.profiles,
    required this.onProfileTap,
  });

  final List<AmityProfile> profiles;
  final ValueChanged<AmityProfile> onProfileTap;

  @override
  Widget build(BuildContext context) {
    if (profiles.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          'Recommendations will appear once profiles are curated.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth * 0.55).clamp(164, 210).toDouble();
        final cardHeight = (cardWidth / 0.72).clamp(220, 290).toDouble();
        return SizedBox(
          height: cardHeight,
          child: ListView.separated(
            physics: const BouncingScrollPhysics(),
            scrollDirection: Axis.horizontal,
            itemCount: profiles.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final profile = profiles[index];
              return SizedBox(
                width: cardWidth,
                child: _ProfileGridCard(
                  profile: profile,
                  onTap: () => onProfileTap(profile),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ProfilesGrid extends StatelessWidget {
  const _ProfilesGrid({
    required this.profiles,
    required this.onProfileTap,
  });

  final List<AmityProfile> profiles;
  final ValueChanged<AmityProfile> onProfileTap;

  @override
  Widget build(BuildContext context) {
    if (profiles.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          'Profiles are still being verified. Check back soon.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width >= 520 ? 3 : 2;
        final spacing = width >= 520 ? 14.0 : 16.0;
        final childAspectRatio = crossAxisCount == 3 ? 0.72 : 0.68;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            childAspectRatio: childAspectRatio,
          ),
          itemCount: profiles.length,
          itemBuilder: (context, index) {
            final profile = profiles[index];
            return _ProfileGridCard(
              profile: profile,
              onTap: () => onProfileTap(profile),
            );
          },
        );
      },
    );
  }
}

class _ProfileGridCard extends StatelessWidget {
  const _ProfileGridCard({
    required this.profile,
    required this.onTap,
  });

  final AmityProfile profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heroTag = 'profile-photo-${profile.id}';

    return TweenAnimationBuilder<double>(
      key: ValueKey(profile.id),
      duration: AppUI.slow,
      curve: AppUI.curve,
      tween: Tween(begin: 0, end: 1),
      builder: (context, t, child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 10),
            child: Transform.scale(
              scale: 0.98 + (t * 0.02),
              child: child,
            ),
          ),
        );
      },
      child: InkWell(
        borderRadius: BorderRadius.circular(AppUI.r24),
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppUI.r24),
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
              borderRadius: BorderRadius.circular(AppUI.r24),
              side: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Hero(
                  tag: heroTag,
                  child: Image.network(
                    profile.primaryPhotoUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: theme.colorScheme.surfaceContainerHighest,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.person_rounded,
                        size: 40,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0),
                        Colors.black.withValues(alpha: 0),
                        Colors.black.withValues(alpha: 75),
                      ],
                      stops: const [0.0, 0.7, 1.0],
                    ),
                  ),
                ),
                if (profile.isRecommended)
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 115),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 60),
                        ),
                      ),
                      child: Text(
                        'Top pick',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${profile.branch} • ${profile.year}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 235),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MaleHomeSection extends StatefulWidget {
  const _MaleHomeSection({
    required this.profiles,
    required this.onProfileTap,
    required this.onSwipe,
  });

  final List<AmityProfile> profiles;
  final ValueChanged<AmityProfile> onProfileTap;
  final VoidCallback onSwipe;

  @override
  State<_MaleHomeSection> createState() => _MaleHomeSectionState();
}

class _MaleHomeSectionState extends State<_MaleHomeSection> {
  int _currentIndex = 0;
  final LikeService _likeService = LikeService();
  final MatchService _matchService = MatchService();
  final UserService _userService = UserService();
  final AuthService _authService = AuthService();
  bool _isProcessingLike = false;
  final Set<String> _processedProfiles = {}; // Phase-2: Track processed profiles to prevent double actions

  Future<void> _handleAction(bool liked, AmityProfile profile) async {
    // Phase-2: Prevent double actions
    if (!mounted || _isProcessingLike || _processedProfiles.contains(profile.id)) {
      return;
    }

    // Mark as processing immediately to prevent double actions
    _processedProfiles.add(profile.id);
    if (liked) {
      setState(() => _isProcessingLike = true);
    }

    // CRITICAL: Remove card from UI IMMEDIATELY before any async operations
    // This prevents "dismissed Dismissible widget still in tree" error
    if (_currentIndex < widget.profiles.length - 1) {
      setState(() {
        _currentIndex++;
      });
    } else {
      setState(() {
        _currentIndex = widget.profiles.length;
      });
    }

    // Track swipe for curiosity system
    widget.onSwipe();

    // Now run async operations in background (after UI update)
    if (liked) {
      // Run like logic in background (non-blocking)
      _processLikeInBackground(profile);
    } else {
      // Pass: update in-memory state only (no Firestore call needed)
      socialState.pass(profile);
      // Reset processing flag after pass
      if (mounted) {
        setState(() => _isProcessingLike = false);
      }
    }
  }

  /// Process like action in background after card is removed from UI
  /// Phase-2: Enhanced with better error handling and state management
  Future<void> _processLikeInBackground(AmityProfile profile) async {
    try {
      // Save like to Firestore (with retry logic built-in)
      await _likeService.handleLike(profile.id);
      
      // Check if matched (handleLike already creates match if mutual)
      final currentUid = _authService.currentUser?.uid ?? '';
      final matched = await _matchService.areMatched(currentUid, profile.id);
      
      // Also update in-memory state for UI consistency
      socialState.like(profile);
      if (matched && !socialState.matchedIds.contains(profile.id)) {
        socialState.like(profile); // Update match state
      }
      
      if (mounted) {
        if (matched) {
          // Show match popup (soulmate or normal based on compatibility)
          // Wrap all logic in try-catch to prevent crashes
          try {
            final currentUserData = await _userService.getCurrentUserData();
            final currentUserPhoto = currentUserData?['photoUrl']?.toString() ?? '';
            final matchedUserPhoto = profile.primaryPhotoUrl;
            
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
                builder: (context) => SoulmatePopup(
                  currentUserPhoto: currentUserPhoto,
                  matchedUserPhoto: matchedUserPhoto,
                  matchedUserName: profile.name,
                  compatibility: soulmateCompatibility,
                  onStartChat: () {
                    Navigator.of(context).pop(); // Close popup
                    Navigator.pushNamed(
                      context,
                      AppRoutes.chatDetail,
                      arguments: ChatDetailArgs(profile: profile),
                    );
                  },
                  onContinueBrowsing: () {
                    Navigator.of(context).pop(); // Close popup
                  },
                ),
              );
            } else {
              // Show normal match popup (either not soulmate, or soulmate already shown)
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
                    Navigator.of(context).pop(); // Close popup
                    Navigator.pushNamed(
                      context,
                      AppRoutes.chatDetail,
                      arguments: ChatDetailArgs(profile: profile),
                    );
                  },
                  onContinueBrowsing: () {
                    Navigator.of(context).pop(); // Close popup
                  },
                ),
              );
            }
          } catch (e) {
            // Fail-safe: if popup logic fails completely, show normal popup
            try {
              final currentUserData = await _userService.getCurrentUserData();
              final currentUserPhoto = currentUserData?['photoUrl']?.toString() ?? '';
              final matchedUserPhoto = profile.primaryPhotoUrl;
              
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
            } catch (fallbackError) {
              // Ultimate fail-safe: silently ignore to prevent crash
            }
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessingLike = false);
      }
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
          'Discover',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Swipe right to Like, left to Pass. Mutual matches unlock chat.',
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
                        // onDismissed is called AFTER the widget is dismissed
                        // So we can safely process the action
                        try {
                          final liked = direction != DismissDirection.endToStart;
                          _handleAction(liked, activeProfile);
                        } catch (e) {
                          // Fail-safe: if swipe action fails, ensure UI is updated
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
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Error processing swipe: ${e.toString()}'),
                                backgroundColor: Theme.of(context).colorScheme.error,
                              ),
                            );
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
                    'You’ve seen all profiles for now.\nNew drops arrive soon.',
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
                    errorBuilder: (_, _, _) => Container(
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
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0),
                        Colors.black.withValues(alpha: 0),
                        Colors.black.withValues(alpha: 90),
                      ],
                      stops: const [0.0, 0.7, 1.0],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 18,
                right: 18,
                bottom: 18,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${profile.branch} • ${profile.year}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 235),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      profile.bio,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 235),
                      ),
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