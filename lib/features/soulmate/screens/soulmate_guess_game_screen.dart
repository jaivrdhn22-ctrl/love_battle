import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../features/profile/models/profile_model.dart';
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
import '../widgets/wrong_selection_banner.dart';
import '../widgets/success_selection_banner.dart';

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

    _revealOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _revealController,
        curve: Curves.easeIn,
      ),
    );
  }

  Future<void> _loadGameData() async {
    try {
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

    if (isCorrect) {
      // Correct guess - save state and show celebration
      await _guessService.handleCorrectGuess();
      _celebrationController.forward();
      await Future.delayed(const Duration(milliseconds: 600));
      _revealController.forward();
    } else {
      // Wrong guess - save state and lock game
      // Banner will be shown automatically in UI when _hasGuessed && !_isCorrectGuess
      await _guessService.handleWrongGuess();
    }
  }

  Future<void> _navigateToHome() async {
    // Navigate to Discover/Home after banner completes (2 seconds)
    if (!mounted) return;
    
    final userData = await _userService.getCurrentUserData();
    final gender = userData?['gender']?.toString() ?? 'female';
    
    // Pop game screen and return to Discover (Home screen)
    Navigator.of(context).pop();
    Navigator.pushReplacementNamed(
      context,
      AppRoutes.home,
      arguments: gender,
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
                'No rare destiny detected right now.',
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
        title: const Text('Soulmate Game'),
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
                          'Pick 1 among 5',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'You have 1 free guess. Tap a profile to reveal your destiny.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 32),
                        // Circular layout for 5 profiles
                        _buildCircularLayout(theme),
                        // Wrong selection banner (shown during wrong guess)
                        if (_hasGuessed && !_isCorrectGuess) ...[
                          const SizedBox(height: 32),
                          WrongSelectionBanner(
                            onComplete: _navigateToHome,
                          ),
                        ],
                        // Success banner (shown after correct guess)
                        if (_hasGuessed && _isCorrectGuess && _soulmateCandidate != null) ...[
                          const SizedBox(height: 32),
                          FadeTransition(
                            opacity: _revealOpacity,
                            child: SuccessSelectionBanner(
                              profile: _soulmateCandidate!,
                              onLike: () => _handleLike(_soulmateCandidate!),
                              onPass: () => _handlePass(_soulmateCandidate!),
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        // Trust microcopy
                        Text(
                          'This game returns whenever a new soulmate joins your universe.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }

  /// Build circular layout for 5 profiles
  Widget _buildCircularLayout(ThemeData theme) {
    return Container(
      height: 400,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Outer circle border (simple border when active, no glow)
          if (_hasGuessed && _isCorrectGuess)
            Container(
              width: 380,
              height: 380,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppThemeKit.lavender.withOpacity(0.3),
                  width: 1.5,
                ),
              ),
            ),
          // Profile options arranged in circle
          ...List.generate(_gameProfiles!.length, (index) {
            final profile = _gameProfiles![index];
            final isSelected = _selectedIndex == index;
            final isRevealed = _hasGuessed && isSelected && _isCorrectGuess;
            final isWrong = _hasGuessed && isSelected && !_isCorrectGuess;
            final isBlurred = !isRevealed && _hasGuessed;

            // Calculate position in circle (evenly spaced, spacing 16 between options)
            // For 5 cards with 100px width and 16px spacing:
            // chord = 100 + 16 = 116px
            // radius = chord / (2 * sin(36°)) ≈ 98.6px
            final angle = (index * 2 * pi / 5) - (pi / 2); // Start from top
            final radius = 98.6; // Calculated for 16px spacing between 100px containers
            final x = radius * cos(angle);
            final y = radius * sin(angle);

            return Positioned(
              left: 200 + x - 50, // Center at 200, offset by half width (50)
              top: 200 + y - 50,  // Center at 200, offset by half height (50)
              child: _CircularProfileOption(
                profile: profile,
                isSelected: isSelected,
                isRevealed: isRevealed,
                isWrong: isWrong,
                isBlurred: isBlurred,
                celebrationScale: _celebrationScale,
                revealOpacity: _revealOpacity,
                onTap: _hasGuessed ? null : () => _handleGuess(index),
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// Circular profile option widget
/// Rounded photo (radius 20), name (weight 600), year (weight 300)
/// Spacing 16 between options
class _CircularProfileOption extends StatelessWidget {
  const _CircularProfileOption({
    required this.profile,
    required this.isSelected,
    required this.isRevealed,
    required this.isWrong,
    required this.isBlurred,
    required this.celebrationScale,
    required this.revealOpacity,
    this.onTap,
  });

  final AmityProfile profile;
  final bool isSelected;
  final bool isRevealed;
  final bool isWrong;
  final bool isBlurred;
  final Animation<double> celebrationScale;
  final Animation<double> revealOpacity;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedBuilder(
        animation: Listenable.merge([celebrationScale, revealOpacity]),
        builder: (context, child) {
          return Transform.scale(
            scale: isRevealed ? celebrationScale.value : 1.0,
            child: Opacity(
              opacity: isWrong ? 0.5 : 1.0,
              child: Container(
                width: 100,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Rounded photo container (radius 20, no glow effects)
                    Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected && isRevealed
                              ? AppThemeKit.lavender.withOpacity(0.3)
                              : theme.colorScheme.outlineVariant,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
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
                            // Status indicator (no glow, simple overlay)
                            if (isRevealed)
                              Positioned.fill(
                                child: Container(
                                  color: AppThemeKit.lavender.withOpacity(0.15),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.favorite_rounded,
                                    size: 32,
                                    color: AppThemeKit.lavender,
                                  ),
                                ),
                              ),
                            if (isWrong)
                              Positioned.fill(
                                child: Container(
                                  color: theme.colorScheme.error.withOpacity(0.1),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 32,
                                    color: theme.colorScheme.error,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Name (weight 600)
                    if (!isBlurred)
                      FadeTransition(
                        opacity: revealOpacity,
                        child: Text(
                          profile.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: true,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    const SizedBox(height: 2),
                    // Year (weight 300)
                    if (!isBlurred)
                      FadeTransition(
                        opacity: revealOpacity,
                        child: Text(
                          profile.year,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: true,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w300,
                            color: AppColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

