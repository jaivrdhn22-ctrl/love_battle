import 'dart:async';
import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_text.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/data/dummy_data.dart';
import '../../../core/state/user_state.dart';
import '../../../shared/services/recommendation_service.dart';
import '../../../shared/widgets/swipe_engine.dart';
import '../../profile/models/profile_model.dart';
import '../../profile/screens/full_profile_screen.dart';
import '../../soulmate/services/soulmate_guess_service.dart';
import '../../soulmate/widgets/soulmate_game_card.dart';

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
                      'Swipe through verified Amity profiles. Chat unlocks after a mutual match.',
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
                    else
                      // Use SwipeEngine for both male and female users
                      SwipeEngine(
                        profiles: _isFemale
                            ? [
                                // For females: recommended profiles first, then others
                                ..._recommendedProfiles,
                                ..._profiles,
                              ]
                            : _profiles,
                        onProfileTap: (profile) => _openProfile(context, profile),
                        onSwipe: () {
                          // Track browse and recheck game eligibility for both genders
                          _guessService.recordBrowse();
                          _checkGameEligibility();
                        },
                        title: _isFemale ? 'Discover' : 'Discover',
                        subtitle: _isFemale
                            ? 'Swipe right to Like, left to Pass. Mutual matches unlock chat.'
                            : 'Swipe right to Like, left to Pass. Mutual matches unlock chat.',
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
