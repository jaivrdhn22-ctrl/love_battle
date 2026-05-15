import 'dart:math';
import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../features/profile/models/profile_model.dart';
import '../../../shared/services/like_service.dart';
import '../../../shared/services/match_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../core/state/social_state.dart';
import '../../../shared/widgets/match_popup.dart';
import '../../../shared/widgets/amor_loader.dart';
import '../../matches/widgets/soulmate_popup.dart';
import '../../chats/screens/chat_detail_screen.dart';
import '../services/soulmate_guess_service.dart';
import '../../premium/services/paywall_service.dart';
import '../services/soulmate_service.dart';
import '../widgets/wrong_selection_banner.dart';
import '../widgets/success_selection_banner.dart';
import '../../premium/services/premium_service.dart';

class SoulmateGuessGameScreen extends StatefulWidget {
  const SoulmateGuessGameScreen({
    super.key,
    this.destinyProfileId,
  });

  final String? destinyProfileId;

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
  bool _isBottomSheetOpen = false;
  bool _isProcessingGuess = false;

  late AnimationController _celebrationController;
  late AnimationController _revealController;
  late AnimationController _blurReductionController;
  late AnimationController _backgroundGlowController;
  late AnimationController _selectionController;
  late AnimationController _breathingController;
  late AnimationController _centerFocusController;

  late Animation<double> _celebrationScale;
  late Animation<double> _revealOpacity;
  late Animation<double> _blurReduction;
  late Animation<double> _backgroundGlow;
  late Animation<double> _selectionScale;
  late Animation<double> _selectionOpacity;
  late Animation<double> _breathing;
  late Animation<double> _centerFocusProgress;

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

    _breathingController = AnimationController(
      duration: const Duration(seconds: 4),
      vsync: this,
    )..repeat(reverse: true);

    _centerFocusController = AnimationController(
      duration: const Duration(milliseconds: 450),
      vsync: this,
    );

    _centerFocusProgress = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _centerFocusController, curve: Curves.easeOutCubic),
    );

    _celebrationScale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _celebrationController, curve: Curves.elasticOut),
    );

    _revealOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _revealController, curve: Curves.easeOutCubic),
    );

    _blurReduction = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _blurReductionController, curve: Curves.easeOutCubic),
    );

    _backgroundGlow = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _backgroundGlowController, curve: Curves.easeOutCubic),
    );

    _selectionScale = Tween<double>(begin: 1.0, end: 1.12).animate(
      CurvedAnimation(parent: _selectionController, curve: Curves.easeOutCubic),
    );

    _selectionOpacity = Tween<double>(begin: 1.0, end: 0.3).animate(
      CurvedAnimation(parent: _selectionController, curve: Curves.easeOutCubic),
    );

    _breathing = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _breathingController, curve: Curves.easeInOut),
    );
  }

  Future<void> _loadGameData() async {
    try {
      final profiles = await _guessService.prepareGameData(
        destinyProfileId: widget.destinyProfileId,
      );
      if (profiles == null || profiles.length != 5) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _gameProfiles = null;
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
      if (mounted) {
        setState(() {
          _isLoading = false;
          _gameProfiles = null;
        });
      }
    }
  }

  Future<void> _handleGuess(int index) async {
    if (_isProcessingGuess || _hasGuessed || _isLoading || _gameProfiles == null || index >= _gameProfiles!.length) {
      return;
    }
    _isProcessingGuess = true;

    final selectedProfile = _gameProfiles![index];
    final isCorrect = _guessService.isCorrectGuess(selectedProfile);

    _selectionController.forward();
    _centerFocusController.forward();

    setState(() {
      _hasGuessed = true;
      _isCorrectGuess = isCorrect;
      _selectedIndex = index;
    });

    if (isCorrect) {
      await _guessService.handleCorrectGuess();
      if (!mounted) return;
      _backgroundGlowController.forward();
      _blurReductionController.forward();
      await Future.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;
      _celebrationController.forward();
      await Future.delayed(const Duration(milliseconds: 600));
      if (!mounted) return;
      _revealController.forward();
      _isProcessingGuess = false;
    } else {
      final isPremium = PremiumService.instance.isPremium;
      final canRetry = isPremium && PremiumService.instance.canUseExtraSoulmateGuess();

      await Future.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;

      await _guessService.handleWrongGuess();
      if (!mounted) return;

      if (!isPremium) {
        _isProcessingGuess = false;
        PaywallService.instance.showForSoulmate(context);
        return;
      }

      if (!canRetry) {
        _isProcessingGuess = false;
        PaywallService.instance.showForSoulmate(context);
        return;
      }

      // Premium user with remaining guesses -> consume exactly once, then show retry UX
      await PremiumService.instance.consumeSoulmateGuess();
      _showRetryBottomSheet();
    }
  }

  void _showRetryBottomSheet() {
    if (!mounted || _isBottomSheetOpen) return;

    _isBottomSheetOpen = true;
    final guessesLeft = PremiumService.instance.soulmateGuessesLeft;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Title
              Text(
                "Not your soulmate 💔",
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),

              const SizedBox(height: 10),

              // Subtitle
              Text(
                guessesLeft > 0
                    ? "You still have $guessesLeft chance${guessesLeft == 1 ? '' : 's'} to find your soulmate 💫"
                    : "No guesses left this month",
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),

              const SizedBox(height: 24),

              // CTA
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    
                    HapticFeedback.lightImpact();
                    Navigator.pop(context);
                    _retryGame();
                  },
                  child: const Text("Try Again"),
                ),
              ),
            ],
          ),
        );
      },
    ).whenComplete(() {
      _isBottomSheetOpen = false;
      _isProcessingGuess = false;    
    });
  }

  void _retryGame() {
    setState(() {
      _hasGuessed = false;
      _selectedIndex = null;
      _isCorrectGuess = false;
      _isProcessingGuess = false;
    });

    _selectionController.reset();
    _centerFocusController.reset();
    _celebrationController.reset();
    _revealController.reset();
    _blurReductionController.reset();
    _backgroundGlowController.reset();
  }

  Future<void> _navigateToHome() async {
    _guessService.startSession();
    
    if (!mounted) return;

    final userData = await _userService.getCurrentUserData();
    if (!mounted) return;

    final gender = userData?['gender']?.toString() ?? 'female';

    if (!mounted) return;
    AppNavigator.pushReplacementNamed(
      context,
      AppRoutes.home,
      arguments: gender,
    );
  }

  Future<void> _handleLike(AmityProfile profile) async {
    try {
      await _likeService.handleLike(profile.id);
      if (!mounted) return;

      final currentUid = _authService.currentUser?.uid ?? '';
      final matched = await _matchService.areMatched(currentUid, profile.id);
      if (!mounted) return;

      socialState.like(profile);
      if (matched && !socialState.matchedIds.contains(profile.id)) {
        socialState.like(profile);
      }

      if (mounted) {
        if (matched) {
          try {
            final currentUserData = await _userService.getCurrentUserData();
            if (!mounted) return;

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
              if (!mounted) return;
              compatibility = compatValue;

              if (compatValue >= 90) {
                isSoulmate = true;
                final alreadyShown = await SoulmateService.hasSoulmatePopupBeenShown(
                  currentUid,
                  profile.id,
                );
                if (!mounted) return;
                shouldShowSoulmatePopup = !alreadyShown;
              }
            } catch (e) {
              compatibility = null;
              isSoulmate = false;
              shouldShowSoulmatePopup = false;
            }

            if (!mounted) return;

            if (isSoulmate && shouldShowSoulmatePopup) {
              await SoulmateService.markSoulmatePopupAsShown(currentUid, profile.id);
              if (!mounted) return;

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
            } else {
              if (!mounted) return;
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
            }
          } catch (e) {
            if (!mounted) return;
            try {
              final currentUserData = await _userService.getCurrentUserData();
              if (!mounted) return;

              final currentUserPhotos = currentUserData?['photos'];
              final currentUserPhoto = currentUserPhotos is List &&
                      currentUserPhotos.isNotEmpty
                  ? (currentUserPhotos.first?.toString() ?? '')
                  : '';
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
      AppNavigator.pop(context);
    }
  }

  Widget _buildErrorCard() {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: context.colors.surface.withOpacity(0.88),
            borderRadius: BorderRadius.circular(AppUI.r28),
            border: Border.all(
              color: AppThemeKit.rosePink.withOpacity(0.12),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.12),
                blurRadius: 24,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.favorite_outline_rounded,
                size: 44,
                color: AppThemeKit.rosePink.withOpacity(0.7),
              ),
              const SizedBox(height: 16),
              Text(
                'No rare destiny detected right now.',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: context.colors.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Keep swiping… something magical might appear soon.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: context.colors.textSecondary,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () {
                  _guessService.startSession();
                  AppNavigator.pop(context);
                },
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Continue Browsing'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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
    _breathingController.dispose();
    _centerFocusController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPremium = PremiumService.instance.isPremium;
    final guessesLeft = PremiumService.instance.soulmateGuessesLeft;

    return WillPopScope(
      onWillPop: () async {
       
        final isPremiumUser = PremiumService.instance.isPremium;
        if (isPremiumUser) {
          await _navigateToHome();
          return false;
        }
        return true;
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Soulmate Game'),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        extendBodyBehindAppBar: true,
        body: AnimatedBuilder(
          animation: _breathing,
          builder: (context, child) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            return Container(
              decoration: BoxDecoration(
                color: isDark ? context.colors.background : null,
                gradient: isDark
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          context.colors.background,
                          context.colors.accentGradient.colors.first.withOpacity(0.14),
                          context.colors.background,
                        ],
                      )
                    : LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color.lerp(
                            const Color(0xFFFFF0F5),
                            const Color(0xFFFDE8F0),
                            _breathing.value * 0.4,
                          )!,
                          const Color(0xFFF3E5F5),
                          Colors.white,
                        ],
                        stops: const [0.0, 0.45, 1.0],
                      ),
              ),
              child: child,
            );
          },
          child: Stack(
            children: [
              // Glow blob 1 — top right
              Positioned(
                top: -60,
                right: -60,
                width: 260,
                height: 260,
                child: AnimatedBuilder(
                  animation: _breathing,
                  builder: (context, _) => Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppThemeKit.rosePink.withOpacity(0.09 + 0.03 * _breathing.value),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Glow blob 2 — bottom left
              Positioned(
                bottom: -80,
                left: -80,
                width: 300,
                height: 300,
                child: AnimatedBuilder(
                  animation: _breathing,
                  builder: (context, _) => Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppThemeKit.rosePink.withOpacity(0.07 + 0.02 * _breathing.value),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Focus lock dim overlay (only when guessed)
              if (_hasGuessed)
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _selectionController,
                    builder: (context, _) => Container(
                      color: Colors.black.withOpacity(0.07 * _selectionController.value),
                    ),
                  ),
                ),
              SafeArea(
                child: _isLoading
                    ? const Center(child: AmorLoader())
                    : _gameProfiles == null
                        ? _buildErrorCard()
                        : SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const SizedBox(height: 20),
                                Text(
                                  'Pick 1 among 5',
                                  style: AppThemeKit.headlineMedium(context).copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: context.colors.textPrimary,
                                    letterSpacing: 0.3,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  isPremium
                                      ? (guessesLeft > 0
                                          ? 'You have $guessesLeft chance${guessesLeft == 1 ? '' : 's'} this month'
                                          : 'No guesses left this month')
                                      : 'You have 1 free guess. Tap a profile to reveal your destiny.',
                                  style: AppThemeKit.bodyMedium(context).copyWith(
                                    color: context.colors.textSecondary,
                                    fontWeight: FontWeight.w400,
                                    letterSpacing: 0.2,
                                    height: 1.4,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 32),
                                _buildCircularLayout(),
                                if (_hasGuessed && !_isCorrectGuess) ...[
                                  const SizedBox(height: 12),
                                  PremiumWrongBanner(
                                    onKeepSwiping: _navigateToHome,
                                    missedProfile: _soulmateCandidate,
                                  ),
                                ],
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
                                Text(
                                  'This game returns whenever a new soulmate joins your universe.',
                                  style: AppThemeKit.bodySmall(context).copyWith(
                                    color: context.colors.textSecondary,
                                    letterSpacing: 0.1,
                                    height: 1.4,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 140),
                              ],
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCircularLayout() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stackCenterX = constraints.maxWidth / 2;
        const stackCenterY = 200.0;
        const cardHalf = 55.0;
        const radius = 98.6;

        final circularPositions = List.generate(5, (index) {
          final angle = (index * 2 * pi / 5) - (pi / 2);
          return Offset(
            stackCenterX + radius * cos(angle) - cardHalf,
            stackCenterY + radius * sin(angle) - cardHalf,
          );
        });

        final targetLeft = stackCenterX - cardHalf;
        const targetTop = stackCenterY - cardHalf;

        final renderOrder = List<int>.generate(5, (i) => i);
        if (_selectedIndex != null) {
          renderOrder.remove(_selectedIndex!);
          renderOrder.add(_selectedIndex!);
        }

        return SizedBox(
          height: 450,
          child: AnimatedBuilder(
            animation: _centerFocusProgress,
            builder: (context, _) {
              final t = _centerFocusProgress.value;

              return Stack(
                children: renderOrder.map((index) {
                  final profile = _gameProfiles![index];
                  final isSelected = _selectedIndex == index;
                  final isRevealed = _hasGuessed && isSelected && _isCorrectGuess;
                  final isWrong = _hasGuessed && isSelected && !_isCorrectGuess;
                  final isBlurred = _hasGuessed && !isSelected;

                  final circularLeft = circularPositions[index].dx;
                  final circularTop = circularPositions[index].dy;

                  final left = isSelected
                      ? circularLeft + (targetLeft - circularLeft) * t
                      : circularLeft;
                  final top = isSelected
                      ? circularTop + (targetTop - circularTop) * t
                      : circularTop;

                  final outerScale = isSelected
                      ? isRevealed
                          ? 1.0 + 0.07 * t
                          : 1.0 + 0.054 * t
                      : 1.0 - 0.07 * t;

                  return Positioned(
                    left: left,
                    top: top,
                    child: Transform.scale(
                      scale: outerScale,
                      alignment: Alignment.center,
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
                        onTap: (_hasGuessed || _isProcessingGuess) ? null : () => _handleGuess(index),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        );
      },
    );
  }
}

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
  late AnimationController _tapController;
  late Animation<double> _floatAnimation;
  late Animation<double> _tapScale;

  @override
  void initState() {
    super.initState();

    _floatController = AnimationController(
      duration: const Duration(milliseconds: 5500),
      vsync: this,
    );
    _floatAnimation = Tween<double>(begin: -4.0, end: 4.0).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOut),
    );
    _floatController.repeat(reverse: true);

    _tapController = AnimationController(
      duration: const Duration(milliseconds: 120),
      vsync: this,
    );
    _tapScale = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _tapController, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _floatController.dispose();
    _tapController.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails _) {
    if (widget.onTap != null) _tapController.forward();
  }

  void _onTapUp(TapUpDetails _) {
    _tapController.reverse();
    widget.onTap?.call();
  }

  void _onTapCancel() {
    _tapController.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      child: AnimatedBuilder(
        animation: Listenable.merge([
          widget.celebrationScale,
          widget.revealOpacity,
          widget.blurReduction,
          widget.selectionScale,
          widget.selectionOpacity,
          _floatAnimation,
          _tapScale,
        ]),
        builder: (context, child) {
          final scale = widget.isSelected && !widget.isRevealed
              ? widget.selectionScale.value * _tapScale.value
              : widget.isRevealed
                  ? 1.0 + (widget.celebrationScale.value * 0.15)
                  : _tapScale.value;

          final nonSelectedScale = widget.isBlurred ? 0.92 : 1.0;

          final opacity = widget.isSelected || !widget.isBlurred
              ? 1.0
              : (widget.selectionOpacity.value * 0.85 + 0.15).clamp(0.35, 1.0);

          final translateY = widget.isSelected ? 0.0 : _floatAnimation.value;

          final effectiveBlur = widget.isWrong
              ? 0.0
              : widget.isSelected && !widget.isRevealed
                  ? 15.0
                  : widget.isRevealed
                      ? 15.0 * (1.0 - widget.blurReduction.value)
                      : widget.isBlurred
                          ? 18.0
                          : 15.0;

          return Transform.translate(
            offset: Offset(0, translateY),
            child: Transform.scale(
              scale: widget.isBlurred ? nonSelectedScale * _tapScale.value : scale,
              child: Opacity(
                opacity: widget.isWrong ? 0.38 : opacity,
                child: SizedBox(
                  width: 110,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ProfileCard(
                        profile: widget.profile,
                        isSelected: widget.isSelected,
                        isRevealed: widget.isRevealed,
                        isWrong: widget.isWrong,
                        effectiveBlur: effectiveBlur,
                        celebrationScale: widget.celebrationScale,
                        theme: theme,
                      ),
                      const SizedBox(height: 10),
                      if (widget.isRevealed) ...[
                        FadeTransition(
                          opacity: widget.revealOpacity,
                          child: Text(
                            widget.profile.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppThemeKit.bodyMedium(context).copyWith(
                              fontWeight: FontWeight.w600,
                              color: context.colors.textPrimary,
                              letterSpacing: 0.2,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 2),
                        FadeTransition(
                          opacity: widget.revealOpacity,
                          child: Text(
                            widget.profile.year,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppThemeKit.bodySmall(context).copyWith(
                              fontWeight: FontWeight.w300,
                              color: context.colors.textSecondary,
                              letterSpacing: 0.1,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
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

class _ProfileCard extends StatefulWidget {
  const _ProfileCard({
    required this.profile,
    required this.isSelected,
    required this.isRevealed,
    required this.isWrong,
    required this.effectiveBlur,
    required this.celebrationScale,
    required this.theme,
  });

  final AmityProfile profile;
  final bool isSelected;
  final bool isRevealed;
  final bool isWrong;
  final double effectiveBlur;
  final Animation<double> celebrationScale;
  final ThemeData theme;

  @override
  State<_ProfileCard> createState() => _ProfileCardState();
}

class _ProfileCardState extends State<_ProfileCard> with TickerProviderStateMixin {
  late AnimationController _heartController;
  late Animation<double> _heartScale;

  late AnimationController _pulseController;
  late Animation<double> _pulseOpacity;

  late AnimationController _shakeController;
  late Animation<double> _shakeOffset;

  bool _revealFired = false;

  @override
  void initState() {
    super.initState();

    _heartController = AnimationController(
      duration: const Duration(milliseconds: 460),
      vsync: this,
    );
    _heartScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.8, end: 1.4),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.4, end: 1.0)
            .chain(CurveTween(curve: Curves.elasticOut)),
        weight: 65,
      ),
    ]).animate(_heartController);

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _pulseOpacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 0.25),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.25, end: 0.0),
        weight: 50,
      ),
    ]).animate(CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut));

    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 120),
      vsync: this,
    );
    _shakeOffset = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: -2.0), weight: 20),
      TweenSequenceItem(tween: Tween<double>(begin: -2.0, end: 2.0), weight: 40),
      TweenSequenceItem(tween: Tween<double>(begin: 2.0, end: -1.0), weight: 25),
      TweenSequenceItem(tween: Tween<double>(begin: -1.0, end: 0.0), weight: 15),
    ]).animate(CurvedAnimation(parent: _shakeController, curve: Curves.easeInOut));

    if (widget.isRevealed) _fireReveal();
  }

  @override
  void didUpdateWidget(_ProfileCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRevealed && !_revealFired) _fireReveal();
  }

  void _fireReveal() {
    _revealFired = true;
    HapticFeedback.mediumImpact();
    _shakeController.forward();
    _pulseController.forward();
    Future.delayed(const Duration(milliseconds: 40), () {
      if (mounted) _heartController.forward();
    });
  }

  @override
  void dispose() {
    _heartController.dispose();
    _pulseController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        widget.celebrationScale,
        _heartScale,
        _pulseOpacity,
        _shakeOffset,
      ]),
      builder: (context, _) {
        return Transform.translate(
          offset: Offset(_shakeOffset.value, 0),
          child: Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              color: context.colors.surface,
              borderRadius: BorderRadius.circular(AppUI.r28),
              border: Border.all(
                color: widget.isRevealed
                    ? AppThemeKit.rosePink
                        .withOpacity(0.45 + 0.15 * widget.celebrationScale.value)
                    : widget.isSelected
                        ? AppThemeKit.rosePink.withOpacity(0.38)
                        : context.colors.border,
                width: widget.isSelected ? 2.5 : 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.12),
                  blurRadius: 24,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppUI.r28),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Profile image
                  Image.network(
                    widget.profile.primaryPhotoUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppThemeKit.rosePink.withOpacity(0.18),
                            AppThemeKit.rosePink.withOpacity(0.08),
                          ],
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.person_rounded,
                        size: 40,
                        color: AppThemeKit.rosePink.withOpacity(0.6),
                      ),
                    ),
                  ),
                  // Single subtle gradient overlay (only when blurred)
                  if (widget.effectiveBlur > 0)
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withOpacity(
                                0.04 * (widget.effectiveBlur / 18).clamp(0, 1)),
                            Colors.black.withOpacity(
                                0.12 * (widget.effectiveBlur / 18).clamp(0, 1)),
                          ],
                        ),
                      ),
                    ),
                  // One soft glass overlay (not revealed, not wrong)
                  if (!widget.isRevealed && !widget.isWrong)
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.black.withOpacity(0.10),
                            Colors.black.withOpacity(0.03),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(AppUI.r28),
                      ),
                    ),
                  // Correct reveal overlay
                  if (widget.isRevealed) ...[
                    // Radial pulse burst layer
                    Container(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment.center,
                          radius: 0.85,
                          colors: [
                            AppThemeKit.rosePink.withOpacity(_pulseOpacity.value),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 1.0],
                        ),
                        borderRadius: BorderRadius.circular(AppUI.r28),
                      ),
                    ),
                    // Ambient glow overlay (driven by celebrationScale)
                    Container(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [
                            AppThemeKit.rosePink.withOpacity(
                                0.10 + 0.08 * widget.celebrationScale.value),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 1.0],
                        ),
                        borderRadius: BorderRadius.circular(AppUI.r28),
                      ),
                      alignment: Alignment.center,
                      child: Transform.scale(
                        scale: _heartScale.value,
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                AppThemeKit.rosePink,
                                AppThemeKit.rosePink.withOpacity(0.75),
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppThemeKit.rosePink.withOpacity(
                                    0.22 + 0.08 * widget.celebrationScale.value),
                                blurRadius: 28 + 6 * widget.celebrationScale.value,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.favorite_rounded,
                            size: 28,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                  // Wrong overlay
                  if (widget.isWrong)
                    Container(
                      color: widget.theme.colorScheme.error.withOpacity(0.12),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.close_rounded,
                        size: 28,
                        color: widget.theme.colorScheme.error,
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