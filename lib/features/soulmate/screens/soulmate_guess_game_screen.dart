import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/constants/app_routes.dart';
import '../../../features/profile/models/profile_model.dart';
import '../../../features/profile/screens/full_profile_screen.dart';
import '../../../shared/services/like_service.dart';
import '../../../shared/services/match_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../core/state/social_state.dart';
import '../../../shared/widgets/match_popup.dart';
import '../../matches/widgets/soulmate_popup.dart';
import '../../chats/screens/chat_detail_screen.dart';
import '../services/soulmate_guess_service.dart';
import '../services/soulmate_service.dart';

/// Soulmate Guess Game Screen
/// Shows 5 blurred profile cards, user has 1 free guess to find the soulmate
class SoulmateGuessGameScreen extends StatefulWidget {
  const SoulmateGuessGameScreen({super.key});

  @override
  State<SoulmateGuessGameScreen> createState() => _SoulmateGuessGameScreenState();
}

class _SoulmateGuessGameScreenState extends State<SoulmateGuessGameScreen>
    with TickerProviderStateMixin {
  final SoulmateGuessService _guessService = SoulmateGuessService();
  final LikeService _likeService = LikeService();
  final MatchService _matchService = MatchService();
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();

  List<AmityProfile>? _gameProfiles;
  AmityProfile? _soulmateCandidate;
  bool _isLoading = true;
  bool _hasGuessed = false;
  bool _isCorrectGuess = false;
  int? _selectedIndex;
  late AnimationController _celebrationController;
  late AnimationController _revealController;
  late Animation<double> _celebrationScale;
  late Animation<double> _celebrationRotation;
  late Animation<double> _revealOpacity;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _loadGameData();
  }

  void _setupAnimations() {
    _celebrationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _revealController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _celebrationScale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _celebrationController,
        curve: Curves.elasticOut,
      ),
    );

    _celebrationRotation = Tween<double>(begin: 0.0, end: 2 * pi).animate(
      CurvedAnimation(
        parent: _celebrationController,
        curve: Curves.easeOut,
      ),
    );

    _revealOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _revealController,
        curve: Curves.easeIn,
      ),
    );
  }

  Future<void> _loadGameData() async {
    try {
      // Phase-2: Check if game is eligible before loading
      final isEligible = await _guessService.isEligible();
      if (!isEligible) {
        // Game not eligible (permanently revealed or in cooldown) - show graceful error card
        if (mounted) {
          setState(() {
            _isLoading = false;
            _gameProfiles = null; // Signal that game failed to load
          });
        }
        return;
      }

      final profiles = await _guessService.prepareGameData();
      if (profiles == null || profiles.length != 5) {
        // No game data available - show graceful error card and return
        if (mounted) {
          setState(() {
            _isLoading = false;
            _gameProfiles = null; // Signal that game failed to load
          });
        }
        return;
      }

      if (mounted) {
        setState(() {
          _gameProfiles = profiles;
          _soulmateCandidate = _guessService.getSoulmateCandidate();
          _isLoading = false;
        });
      }
    } catch (e) {
      // Gracefully handle error - show error card instead of crashing
      if (mounted) {
        setState(() {
          _isLoading = false;
          _gameProfiles = null; // Signal that game failed to load
        });
      }
    }
  }

  Future<void> _handleGuess(int index) async {
    if (_hasGuessed || _gameProfiles == null || index >= _gameProfiles!.length) {
      return;
    }

    final selectedProfile = _gameProfiles![index];
    final isCorrect = _guessService.isCorrectGuess(selectedProfile);

    setState(() {
      _hasGuessed = true;
      _isCorrectGuess = isCorrect;
      _selectedIndex = index;
    });

    // Mark game as played
    _guessService.markGameAsPlayed();

    if (isCorrect) {
      // Correct guess - save state and show celebration
      await _guessService.handleCorrectGuess();
      _celebrationController.forward();
      await Future.delayed(const Duration(milliseconds: 600));
      _revealController.forward();
    } else {
      // Wrong guess - save state with cooldown and show emotional popup
      await _guessService.handleWrongGuess();
      await Future.delayed(const Duration(milliseconds: 500));
      if (mounted) {
        await _showWrongGuessPopup();
      }
    }
  }

  Future<void> _showWrongGuessPopup() async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppUI.r24),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.favorite_outline_rounded,
              size: 48,
              color: Theme.of(context).colorScheme.error.withValues(alpha: 200),
            ),
            const SizedBox(height: 16),
            Text(
              'Wrong guess 😩',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Try again later. You can play again after 24 hours.\nKeep swiping… the right person will reveal themselves ❤️',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop(); // Close popup
              Navigator.of(context).pop(); // Return to home
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleLike(AmityProfile profile) async {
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
          // Show match popup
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
                final alreadyShown = await SoulmateService.hasSoulmatePopupBeenShown(
                  currentUid,
                  profile.id,
                );
                shouldShowSoulmatePopup = !alreadyShown;
              }
            } catch (e) {
              compatibility = null;
              isSoulmate = false;
              shouldShowSoulmatePopup = false;
            }
            
            if (isSoulmate && shouldShowSoulmatePopup) {
              await SoulmateService.markSoulmatePopupAsShown(currentUid, profile.id);
              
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
          } catch (e) {
            // Fail-safe: show normal popup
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
              // Ultimate fail-safe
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
    }
  }

  void _handlePass(AmityProfile profile) {
    socialState.pass(profile);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _openProfile(AmityProfile profile) {
    Navigator.pushNamed(
      context,
      AppRoutes.profile,
      arguments: FullProfileArgs(profile: profile),
    );
  }

  /// Builds a soft, subtle error card when game fails to load
  /// Replaces ugly black SnackBar with premium UI
  Widget _buildErrorCard() {
    final theme = Theme.of(context);
    
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                theme.colorScheme.primary.withValues(alpha: 8),
                theme.colorScheme.secondary.withValues(alpha: 5),
              ],
            ),
            borderRadius: BorderRadius.circular(AppUI.r24),
            border: Border.all(
              color: theme.colorScheme.primary.withValues(alpha: 20),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: theme.colorScheme.primary.withValues(alpha: 5),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.favorite_outline_rounded,
                size: 48,
                color: theme.colorScheme.primary.withValues(alpha: 200),
              ),
              const SizedBox(height: 16),
              Text(
                'No rare destiny detected right now ❤️',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Keep swiping… something magical might appear soon.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Continue Browsing'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _celebrationController.dispose();
    _revealController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Soulmate Guess Game'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _gameProfiles == null
                ? _buildErrorCard()
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Instructions
                        Text(
                          'Find your soulmate among these 5 profiles',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'You have 1 free guess. Tap a card to reveal your destiny.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 32),
                        // Game cards grid
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 16,
                            crossAxisSpacing: 16,
                            childAspectRatio: 0.75,
                          ),
                          itemCount: _gameProfiles!.length,
                          itemBuilder: (context, index) {
                            final profile = _gameProfiles![index];
                            final isSelected = _selectedIndex == index;
                            final isRevealed = _hasGuessed && isSelected && _isCorrectGuess;
                            final isWrong = _hasGuessed && isSelected && !_isCorrectGuess;

                            return _GameCard(
                              profile: profile,
                              isBlurred: !isRevealed && _hasGuessed,
                              isSelected: isSelected,
                              isCorrect: isRevealed,
                              isWrong: isWrong,
                              celebrationScale: _celebrationScale,
                              celebrationRotation: _celebrationRotation,
                              revealOpacity: _revealOpacity,
                              onTap: _hasGuessed ? null : () => _handleGuess(index),
                            );
                          },
                        ),
                        // Success message and actions (shown after correct guess)
                        if (_hasGuessed && _isCorrectGuess && _soulmateCandidate != null) ...[
                          const SizedBox(height: 32),
                          FadeTransition(
                            opacity: _revealOpacity,
                            child: Column(
                              children: [
                                Text(
                                  'Fate chose you well ❤️',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: theme.colorScheme.primary,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'This rare connection is real.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 24),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    FilledButton.icon(
                                      onPressed: () => _openProfile(_soulmateCandidate!),
                                      icon: const Icon(Icons.person_outline_rounded),
                                      label: const Text('Open Profile'),
                                      style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 20,
                                          vertical: 12,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    FilledButton.icon(
                                      onPressed: () => _handleLike(_soulmateCandidate!),
                                      icon: const Icon(Icons.favorite_rounded),
                                      label: const Text('Like'),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: theme.colorScheme.primary,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 20,
                                          vertical: 12,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    OutlinedButton.icon(
                                      onPressed: () => _handlePass(_soulmateCandidate!),
                                      icon: const Icon(Icons.close_rounded),
                                      label: const Text('Pass'),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 20,
                                          vertical: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
      ),
    );
  }
}

/// Game card widget with blur effect
class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.profile,
    required this.isBlurred,
    required this.isSelected,
    required this.isCorrect,
    required this.isWrong,
    required this.celebrationScale,
    required this.celebrationRotation,
    required this.revealOpacity,
    this.onTap,
  });

  final AmityProfile profile;
  final bool isBlurred;
  final bool isSelected;
  final bool isCorrect;
  final bool isWrong;
  final Animation<double> celebrationScale;
  final Animation<double> celebrationRotation;
  final Animation<double> revealOpacity;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedBuilder(
        animation: Listenable.merge([celebrationScale, celebrationRotation, revealOpacity]),
        builder: (context, child) {
          return Transform.scale(
            scale: isCorrect ? celebrationScale.value : 1.0,
            child: Transform.rotate(
              angle: isCorrect ? celebrationRotation.value : 0.0,
              child: Opacity(
                opacity: isWrong ? 0.5 : 1.0,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppUI.r24),
                    border: Border.all(
                      color: isCorrect
                          ? theme.colorScheme.primary
                          : isWrong
                              ? theme.colorScheme.error
                              : theme.colorScheme.outlineVariant,
                      width: isSelected ? 3 : 1.5,
                    ),
                    boxShadow: [
                      if (isCorrect)
                        BoxShadow(
                          color: theme.colorScheme.primary.withValues(alpha: 40),
                          blurRadius: 16,
                          spreadRadius: 2,
                        ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppUI.r24),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Profile image
                        Image.network(
                          profile.primaryPhotoUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: theme.colorScheme.surfaceContainerHighest,
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.person_rounded,
                              size: 40,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        // Blur overlay
                        if (isBlurred)
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 20),
                              ),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                                child: Container(
                                  color: Colors.transparent,
                                ),
                              ),
                            ),
                          ),
                        // Gradient overlay
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0),
                                  Colors.black.withValues(alpha: 0),
                                  Colors.black.withValues(alpha: isBlurred ? 40 : 75),
                                ],
                                stops: const [0.0, 0.7, 1.0],
                              ),
                            ),
                          ),
                        ),
                        // Status indicator
                        if (isCorrect)
                          Positioned.fill(
                            child: Container(
                              color: theme.colorScheme.primary.withValues(alpha: 20),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.favorite_rounded,
                                size: 48,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        if (isWrong)
                          Positioned.fill(
                            child: Container(
                              color: theme.colorScheme.error.withValues(alpha: 10),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.close_rounded,
                                size: 48,
                                color: theme.colorScheme.error,
                              ),
                            ),
                          ),
                        // Profile info (only shown when revealed)
                        if (!isBlurred)
                          Positioned(
                            left: 12,
                            right: 12,
                            bottom: 12,
                            child: FadeTransition(
                              opacity: revealOpacity,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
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
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

