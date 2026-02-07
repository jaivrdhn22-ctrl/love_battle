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
  late AnimationController _blurReductionController;
  late AnimationController _backgroundGlowController;
  late AnimationController _selectionController;
  late Animation<double> _celebrationScale;
  late Animation<double> _revealOpacity;
  late Animation<double> _blurReduction;
  late Animation<double> _backgroundGlow;
  late Animation<double> _selectionScale;
  late Animation<double> _selectionOpacity;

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

    _blurReductionController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _backgroundGlowController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );

    _selectionController = AnimationController(
      duration: const Duration(milliseconds: 500),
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

    _blurReduction = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _blurReductionController,
        curve: Curves.easeOut,
      ),
    );

    _backgroundGlow = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _backgroundGlowController,
        curve: Curves.easeInOut,
      ),
    );

    _selectionScale = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(
        parent: _selectionController,
        curve: Curves.easeOutCubic,
      ),
    );

    _selectionOpacity = Tween<double>(begin: 1.0, end: 0.3).animate(
      CurvedAnimation(
        parent: _selectionController,
        curve: Curves.easeOutCubic,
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

    // Start selection animation
    _selectionController.forward();

    setState(() {
      _hasGuessed = true;
      _isCorrectGuess = isCorrect;
      _selectedIndex = index;
    });

    if (isCorrect) {
      // Correct guess - save state and show celebration
      await _guessService.handleCorrectGuess();
      // Increase background glow
      _backgroundGlowController.forward();
      // Start blur reduction animation
      _blurReductionController.forward();
      await Future.delayed(const Duration(milliseconds: 400));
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
            borderRadius: BorderRadius.circular(AppUI.r28),
            border: Border.all(
              color: theme.colorScheme.primary.withValues(alpha: 20),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: theme.colorScheme.primary.withValues(alpha: 10),
                blurRadius: 32,
                offset: const Offset(0, 4),
                spreadRadius: 0,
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
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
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
    _blurReductionController.dispose();
    _backgroundGlowController.dispose();
    _selectionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Soulmate Game'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      extendBodyBehindAppBar: true,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFFFF0F5), // Soft pink
              const Color(0xFFF3E5F5), // Soft lavender
              const Color(0xFFFFF5F8), // Soft pink-white
              Colors.white,
            ],
            stops: const [0.0, 0.3, 0.6, 1.0],
          ),
        ),
        child: Stack(
          children: [
            // Cinematic floating radial glow blobs with depth
            // Top-right pink glow
            Positioned(
              top: -80,
              right: -80,
              width: 280,
              height: 280,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppThemeKit.rosePink.withOpacity(0.16),
                      AppThemeKit.rosePink.withOpacity(0.08),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.5, 1.0],
                  ),
                ),
              ),
            ),
            // Bottom-left lavender glow
            Positioned(
              bottom: -100,
              left: -100,
              width: 320,
              height: 320,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppThemeKit.lavender.withOpacity(0.13),
                      AppThemeKit.lavender.withOpacity(0.07),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.5, 1.0],
                  ),
                ),
              ),
            ),
            // Center-top subtle glow
            Positioned(
              top: 100,
              left: MediaQuery.of(context).size.width / 2 - 100,
              width: 200,
              height: 200,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppThemeKit.rosePink.withOpacity(0.10),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Bottom-right accent glow
            Positioned(
              bottom: 150,
              right: 50,
              width: 180,
              height: 180,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppThemeKit.lavender.withOpacity(0.12),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Animated background glow when soulmate revealed
            AnimatedBuilder(
              animation: _backgroundGlow,
              builder: (context, child) {
                return Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 1.5,
                        colors: [
                          AppThemeKit.rosePink.withOpacity(0.08 * _backgroundGlow.value),
                          AppThemeKit.lavender.withOpacity(0.05 * _backgroundGlow.value),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.6, 1.0],
                      ),
                    ),
                  ),
                );
              },
            ),
            SafeArea(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _gameProfiles == null
                      ? _buildErrorCard()
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 20),
                              // Premium instructions
                              Text(
                                'Pick 1 among 5',
                                style: AppThemeKit.headlineMedium.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppThemeKit.textPrimary,
                                  letterSpacing: 0.3,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'You have 1 free guess. Tap a profile to reveal your destiny.',
                                style: AppThemeKit.bodyMedium.copyWith(
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w400,
                                  letterSpacing: 0.2,
                                  height: 1.4,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 32),
                              // Circular layout for 5 profiles
                              _buildCircularLayout(theme),
                        // Wrong selection banner (shown during wrong guess)
                        if (_hasGuessed && !_isCorrectGuess) ...[
                          const SizedBox(height: 24),
                          WrongSelectionBanner(
                            onComplete: _navigateToHome,
                          ),
                        ],
                        // Success banner (shown after correct guess)
                        if (_hasGuessed && _isCorrectGuess && _soulmateCandidate != null) ...[
                          const SizedBox(height: 24),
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
                                style: AppThemeKit.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                  letterSpacing: 0.1,
                                  height: 1.4,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  /// Build circular layout for 5 profiles with premium effects
  Widget _buildCircularLayout(ThemeData theme) {
    return Container(
      height: 450,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Circular glow aura behind all cards (enhanced)
          AnimatedBuilder(
            animation: _backgroundGlow,
            builder: (context, child) {
              return Container(
                width: 420,
                height: 420,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppThemeKit.rosePink.withOpacity(0.06 + (0.08 * _backgroundGlow.value)),
                      AppThemeKit.lavender.withOpacity(0.04 + (0.05 * _backgroundGlow.value)),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.5, 1.0],
                  ),
                ),
              );
            },
          ),
          // Outer circle border with enhanced glow when correct
          if (_hasGuessed && _isCorrectGuess)
            AnimatedBuilder(
              animation: _celebrationScale,
              builder: (context, child) {
                return Container(
                  width: 380 + (20 * _celebrationScale.value),
                  height: 380 + (20 * _celebrationScale.value),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppThemeKit.lavender.withOpacity(0.28 + (0.21 * _celebrationScale.value)),
                      width: 2 + (1 * _celebrationScale.value),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppThemeKit.lavender.withOpacity(0.10 + (0.12 * _celebrationScale.value)),
                        blurRadius: 32 + (8 * _celebrationScale.value),
                        spreadRadius: 1 + (2 * _celebrationScale.value),
                      ),
                      BoxShadow(
                        color: AppThemeKit.rosePink.withOpacity(0.08 + (0.10 * _celebrationScale.value)),
                        blurRadius: 36 + (4 * _celebrationScale.value),
                        spreadRadius: 0.5 + (1 * _celebrationScale.value),
                      ),
                    ],
                  ),
                );
              },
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
                blurReduction: _blurReduction,
                selectionScale: _selectionScale,
                selectionOpacity: _selectionOpacity,
                onTap: _hasGuessed ? null : () => _handleGuess(index),
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// Circular profile option widget with premium blur cards
/// Premium rounded corners, glass overlay, glowing border, floating animation
class _CircularProfileOption extends StatefulWidget {
  const _CircularProfileOption({
    required this.profile,
    required this.isSelected,
    required this.isRevealed,
    required this.isWrong,
    required this.isBlurred,
    required this.celebrationScale,
    required this.revealOpacity,
    required this.blurReduction,
    required this.selectionScale,
    required this.selectionOpacity,
    this.onTap,
  });

  final AmityProfile profile;
  final bool isSelected;
  final bool isRevealed;
  final bool isWrong;
  final bool isBlurred;
  final Animation<double> celebrationScale;
  final Animation<double> revealOpacity;
  final Animation<double> blurReduction;
  final Animation<double> selectionScale;
  final Animation<double> selectionOpacity;
  final VoidCallback? onTap;

  @override
  State<_CircularProfileOption> createState() => _CircularProfileOptionState();
}

class _CircularProfileOptionState extends State<_CircularProfileOption>
    with TickerProviderStateMixin {
  late AnimationController _floatController;
  late AnimationController _breathingGlowController;
  late Animation<double> _floatAnimation;
  late Animation<double> _breathingGlow;

  @override
  void initState() {
    super.initState();
    // Subtle floating animation (very slow up-down movement)
    _floatController = AnimationController(
      duration: const Duration(seconds: 4),
      vsync: this,
    );
    _floatAnimation = Tween<double>(begin: -8.0, end: 8.0).animate(
      CurvedAnimation(
        parent: _floatController,
        curve: Curves.easeInOut,
      ),
    );
    _floatController.repeat(reverse: true);

    // Breathing glow animation (very slow luxury feel)
    _breathingGlowController = AnimationController(
      duration: const Duration(milliseconds: 3000),
      vsync: this,
    );
    _breathingGlow = Tween<double>(begin: 0.3, end: 0.7).animate(
      CurvedAnimation(
        parent: _breathingGlowController,
        curve: Curves.easeInOut,
      ),
    );
    _breathingGlowController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _floatController.dispose();
    _breathingGlowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSelected = widget.isSelected;
    final isRevealed = widget.isRevealed;
    final isWrong = widget.isWrong;
    final isBlurred = widget.isBlurred;

    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: Listenable.merge([
          widget.celebrationScale,
          widget.revealOpacity,
          widget.blurReduction,
          widget.selectionScale,
          widget.selectionOpacity,
          _floatAnimation,
          _breathingGlow,
        ]),
        builder: (context, child) {
          // Scale to center when selected (smooth animation)
          final scale = isSelected && !isRevealed
              ? widget.selectionScale.value
              : isRevealed
                  ? 1.0 + (widget.celebrationScale.value * 0.15)
                  : 1.0;

          // Fade and blur more when other cards are selected (smooth)
          final opacity = isSelected || !widget.isBlurred
              ? 1.0
              : isBlurred
                  ? widget.selectionOpacity.value
                  : 1.0;

          // Floating animation (only when not selected)
          final translateY = isSelected ? 0.0 : _floatAnimation.value;

          // Blur reduction for selected card (smooth reveal)
          final blurAmount = isSelected && isRevealed
              ? 15.0 * (1.0 - widget.blurReduction.value)
              : (!isRevealed && !isSelected)
                  ? 15.0
                  : isBlurred
                      ? 18.0
                      : 0.0;

          // Breathing glow intensity
          final glowIntensity = _breathingGlow.value;

          return Transform.translate(
            offset: Offset(0, translateY),
            child: Transform.scale(
              scale: scale,
              child: Opacity(
                opacity: isWrong ? 0.4 : opacity,
                child: Container(
                  width: 110,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Premium blur card with ultra glassmorphism
                      Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppUI.r28),
                          border: Border.all(
                            color: isSelected && isRevealed
                                ? AppThemeKit.lavender.withOpacity(0.49 + (0.14 * widget.celebrationScale.value))
                                : isSelected
                                    ? AppThemeKit.rosePink.withOpacity(0.35 + (0.21 * glowIntensity))
                                    : Colors.white.withOpacity(0.4 + (0.2 * glowIntensity)),
                            width: isSelected ? 3.0 : 2.0,
                          ),
                          boxShadow: [
                            // Breathing glow shadow - luxury soft
                            if (!isSelected && !isBlurred)
                              BoxShadow(
                                color: AppThemeKit.rosePink.withOpacity(0.10 * glowIntensity),
                                blurRadius: 32 + (8 * glowIntensity),
                                spreadRadius: 0.5 + (1 * glowIntensity),
                              ),
                            // Selection glow - subtle luxury
                            if (isSelected)
                              BoxShadow(
                                color: AppThemeKit.rosePink.withOpacity(0.12 + (0.08 * widget.selectionScale.value)),
                                blurRadius: 36 + (4 * widget.selectionScale.value),
                                spreadRadius: 1 + (2 * widget.selectionScale.value),
                              ),
                            // Reveal celebration glow - premium soft
                            if (isRevealed)
                              BoxShadow(
                                color: AppThemeKit.lavender.withOpacity(0.10 + (0.12 * widget.celebrationScale.value)),
                                blurRadius: 38 + (2 * widget.celebrationScale.value),
                                spreadRadius: 1 + (2 * widget.celebrationScale.value),
                              ),
                            // Depth shadow - luxury soft
                            BoxShadow(
                              color: Colors.black.withOpacity(0.10),
                              blurRadius: 32,
                              offset: const Offset(0, 6),
                              spreadRadius: 0,
                            ),
                            BoxShadow(
                              color: Colors.black.withOpacity(0.08),
                              blurRadius: 16,
                              offset: const Offset(0, 2),
                              spreadRadius: 0,
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AppUI.r28),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // Profile image with strong blur
                              Image.network(
                                widget.profile.primaryPhotoUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        AppThemeKit.rosePink.withOpacity(0.2),
                                        AppThemeKit.lavender.withOpacity(0.15),
                                      ],
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.person_rounded,
                                    size: 40,
                                    color: AppThemeKit.rosePink,
                                  ),
                                ),
                              ),
                              // Strong blur overlay (mystery effect) with smooth reduction
                              if (blurAmount > 0)
                                Positioned.fill(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.black.withOpacity(0.15 * (blurAmount / 15)),
                                          Colors.black.withOpacity(0.35 * (blurAmount / 15)),
                                        ],
                                      ),
                                    ),
                                    child: BackdropFilter(
                                      filter: ImageFilter.blur(
                                        sigmaX: blurAmount,
                                        sigmaY: blurAmount,
                                      ),
                                      child: Container(
                                        color: Colors.transparent,
                                      ),
                                    ),
                                  ),
                                ),
                              // Premium glassmorphism overlay
                              if (!isRevealed && !isWrong)
                                Positioned.fill(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Colors.white.withOpacity(0.25 + (0.1 * glowIntensity)),
                                          Colors.white.withOpacity(0.1 + (0.05 * glowIntensity)),
                                          Colors.white.withOpacity(0.05),
                                        ],
                                        stops: const [0.0, 0.4, 1.0],
                                      ),
                                      borderRadius: BorderRadius.circular(AppUI.r28),
                                    ),
                                  ),
                                ),
                              // Soft gradient shine (premium)
                              if (!isRevealed && !isWrong)
                                Positioned.fill(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Colors.white.withOpacity(0.3 + (0.2 * glowIntensity)),
                                          Colors.white.withOpacity(0.1),
                                          Colors.transparent,
                                          Colors.transparent,
                                        ],
                                        stops: const [0.0, 0.25, 0.5, 1.0],
                                      ),
                                      borderRadius: BorderRadius.circular(AppUI.r28),
                                    ),
                                  ),
                                ),
                              // Breathing glow overlay (very subtle)
                              if (!isRevealed && !isWrong && !isSelected)
                                Positioned.fill(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: RadialGradient(
                                        center: Alignment.topLeft,
                                        radius: 1.2,
                                        colors: [
                                          AppThemeKit.rosePink.withOpacity(0.05 * glowIntensity),
                                          Colors.transparent,
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(AppUI.r28),
                                    ),
                                  ),
                                ),
                              // Status indicator with enhanced glow (reveal moment)
                              if (isRevealed)
                                AnimatedBuilder(
                                  animation: widget.celebrationScale,
                                  builder: (context, child) {
                                    return Positioned.fill(
                                      child: Container(
                                        decoration: BoxDecoration(
                                          gradient: RadialGradient(
                                            colors: [
                                              AppThemeKit.lavender.withOpacity(0.21 + (0.14 * widget.celebrationScale.value)),
                                              AppThemeKit.rosePink.withOpacity(0.14 + (0.10 * widget.celebrationScale.value)),
                                              Colors.transparent,
                                            ],
                                            stops: const [0.0, 0.5, 1.0],
                                          ),
                                          borderRadius: BorderRadius.circular(AppUI.r28),
                                        ),
                                        alignment: Alignment.center,
                                        child: Transform.scale(
                                          scale: 1.0 + (0.2 * widget.celebrationScale.value),
                                          child: Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient: LinearGradient(
                                                colors: [
                                                  AppThemeKit.lavender,
                                                  AppThemeKit.rosePink,
                                                ],
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: AppThemeKit.lavender.withOpacity(0.12 + (0.08 * widget.celebrationScale.value)),
                                                  blurRadius: 32 + (8 * widget.celebrationScale.value),
                                                  spreadRadius: 1 + (1 * widget.celebrationScale.value),
                                                ),
                                                BoxShadow(
                                                  color: AppThemeKit.rosePink.withOpacity(0.10 + (0.08 * widget.celebrationScale.value)),
                                                  blurRadius: 28 + (4 * widget.celebrationScale.value),
                                                  spreadRadius: 0.5,
                                                ),
                                              ],
                                            ),
                                            child: const Icon(
                                              Icons.favorite_rounded,
                                              size: 32,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              if (isWrong)
                                Positioned.fill(
                                  child: Container(
                                    color: theme.colorScheme.error
                                        .withOpacity(0.15),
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
                      const SizedBox(height: 12),
                      // Name (weight 600) - only show when revealed with premium animation
                      if (!isBlurred && isRevealed)
                        FadeTransition(
                          opacity: widget.revealOpacity,
                          child: Transform.translate(
                            offset: Offset(0, 10 * (1 - widget.revealOpacity.value)),
                            child: Text(
                              widget.profile.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppThemeKit.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                                color: AppThemeKit.textPrimary,
                                letterSpacing: 0.2,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      const SizedBox(height: 4),
                      // Year (weight 300) - only show when revealed with premium animation
                      if (!isBlurred && isRevealed)
                        FadeTransition(
                          opacity: widget.revealOpacity,
                          child: Transform.translate(
                            offset: Offset(0, 8 * (1 - widget.revealOpacity.value)),
                            child: Text(
                              widget.profile.year,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppThemeKit.bodySmall.copyWith(
                                fontWeight: FontWeight.w300,
                                color: AppColors.textSecondary,
                                letterSpacing: 0.1,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                    ],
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

