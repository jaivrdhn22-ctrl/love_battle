import 'dart:math';
import 'dart:ui';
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

// ─── Cinematic Palette ────────────────────────────────────────────────────────
const _kDeepBlack     = Color(0xFF080610);
const _kDarkPurple    = Color(0xFF110D1E);
const _kMidnightPlum  = Color(0xFF1A1128);
const _kWineGlow      = Color(0xFF4A1535);
const _kRosePink      = Color(0xFFE8336A);
const _kRoseDim       = Color(0xFFB02355);
const _kRoseWhisper   = Color(0xFFFF7BA8);
const _kGoldAccent    = Color(0xFFD4A853);
const _kTextPrimary   = Color(0xFFF5EEF8);
const _kTextSecondary = Color(0xFF9B8FAD);

// ─── Constants ────────────────────────────────────────────────────────────────
const _kCardW         = 205.0;
const _kCardH         = 315.0;
const _kCardRadius    = 28.0;
const _kViewportFrac  = 0.84;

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
  // ── Services ──────────────────────────────────────────────────────────────
  final SoulmateGuessService _guessService = SoulmateGuessService();
  final LikeService          _likeService  = LikeService();
  final MatchService         _matchService = MatchService();
  final AuthService          _authService  = AuthService();
  final UserService          _userService  = UserService();

  // ── Game state ────────────────────────────────────────────────────────────
  List<AmityProfile>? _gameProfiles;
  AmityProfile?       _soulmateCandidate;
  bool _isLoading          = true;
  bool _hasGuessed         = false;
  bool _isCorrectGuess     = false;
  int? _selectedIndex;
  bool _isBottomSheetOpen  = false;
  bool _isProcessingGuess  = false;

  // ── Carousel state ────────────────────────────────────────────────────────
  late PageController _pageController;
  int   _currentPage   = 2; // Start on center card (index 2 of 5)
  double _pageValue    = 2.0;

  // ── Existing animation controllers (preserved) ────────────────────────────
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

  // ── New atmosphere controllers ────────────────────────────────────────────
  late AnimationController _particleController;
  late AnimationController _ambientController;
  late Animation<double>   _ambientGlow;

  // ── Card float/swing — starts immediately when screen appears ─────────────
  late AnimationController _cardMotionController;
  bool _cardMotionStarted = false;

  // ── Looping swipe hint: cards sway L/R until the user touches carousel ────
  late AnimationController _introDriftController;
  late Animation<double>   _introDrift;
  bool _carouselHintActive = true;

  // ── Particles ─────────────────────────────────────────────────────────────
  final List<_Particle> _particles = [];
  final Random _rng = Random(42);

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      viewportFraction: _kViewportFrac,
      initialPage: _currentPage,
    )..addListener(_onPageScroll);
    _generateParticles();
    _setupAnimations();
    _loadGameData();
  }

  void _generateParticles() {
    for (int i = 0; i < 16; i++) {
      _particles.add(_Particle(
        x:       _rng.nextDouble(),
        y:       _rng.nextDouble(),
        r:       0.6 + _rng.nextDouble() * 0.9,
        speed:   0.0006 + _rng.nextDouble() * 0.0008,
        phase:   _rng.nextDouble() * 2 * pi,
        opacity: 0.03 + _rng.nextDouble() * 0.09,
      ));
    }
  }

  void _onPageScroll() {
    if (!mounted) return;
    _stopCarouselHint();
    _syncPageValue();
  }

  void _stopCarouselHint() {
    if (!_carouselHintActive) return;
    setState(() => _carouselHintActive = false);
    _introDriftController.stop();
    _introDriftController.value = 0.0;
  }

  void _syncPageValue() {
    if (!mounted) return;
    final page = _pageController.hasClients
        ? (_pageController.page ?? _currentPage.toDouble())
        : _currentPage.toDouble();
    if (page == _pageValue) return;
    setState(() => _pageValue = page);
  }

  void _startCarouselHint() {
    if (!_carouselHintActive || _hasGuessed || _gameProfiles == null) return;
    if (!_introDriftController.isAnimating) {
      _introDriftController.forward(from: 0);
    }
  }

  double get _introPageNudge =>
      (_hasGuessed || !_carouselHintActive) ? 0.0 : _introDrift.value * 0.14;

  void _precacheCardPhotos(List<AmityProfile> profiles) {
    for (final profile in profiles) {
      final url = profile.primaryPhotoUrl;
      if (url.isNotEmpty) {
        precacheImage(NetworkImage(url), context);
      }
    }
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
    _particleController = AnimationController(
      duration: const Duration(seconds: 20),
      vsync: this,
    )..repeat();
    _ambientController = AnimationController(
      duration: const Duration(seconds: 6),
      vsync: this,
    )..repeat(reverse: true);

    // ── Card motion: ambient vertical float (continuous, not horizontal) ────
    _cardMotionController = AnimationController(
      duration: const Duration(milliseconds: 5500),
      vsync: this,
    )..repeat(reverse: true);
    _cardMotionStarted = true;

    _introDriftController = AnimationController(
      duration: const Duration(milliseconds: 3400),
      vsync: this,
    );
    _introDrift = TweenSequence<double>([
      // Inhale: perceptible in the first ~700ms, then eases off.
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: -1.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 38,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: -1.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOutSine)),
        weight: 32,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInCubic)),
        weight: 30,
      ),
    ]).animate(_introDriftController);
    _introDriftController.addStatusListener((status) {
      if (status == AnimationStatus.completed &&
          _carouselHintActive &&
          !_hasGuessed &&
          mounted) {
        _introDriftController.forward(from: 0);
      }
    });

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
    _ambientGlow = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ambientController, curve: Curves.easeInOut),
    );
  }

  // ── Game logic (fully preserved) ──────────────────────────────────────────
  Future<void> _loadGameData() async {
    try {
      final canPlay = await _guessService.isEligible();
      if (!canPlay) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _gameProfiles = null;
          });
        }
        return;
      }

      final profiles = await _guessService.prepareGameData(
        destinyProfileId: widget.destinyProfileId,
      );
      if (profiles == null || profiles.length != 5) {
        if (mounted) {
          setState(() { _isLoading = false; _gameProfiles = null; });
        }
        return;
      }
      if (mounted) {
        setState(() {
          _gameProfiles       = profiles;
          _soulmateCandidate  = _guessService.getSoulmateCandidate();
          _isLoading          = false;
        });
        _precacheCardPhotos(profiles);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _syncPageValue();
          _startCarouselHint();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() { _isLoading = false; _gameProfiles = null; });
      }
    }
  }

  Future<void> _handleGuess(int index) async {
    if (_isProcessingGuess || _hasGuessed || _isLoading ||
        _gameProfiles == null || index >= _gameProfiles!.length) return;
    _isProcessingGuess = true;
    _stopCarouselHint();

    final selectedProfile = _gameProfiles![index];
    final isCorrect       = _guessService.isCorrectGuess(selectedProfile);

    _selectionController.forward();
    _centerFocusController.forward();

    setState(() {
      _hasGuessed      = true;
      _isCorrectGuess  = isCorrect;
      _selectedIndex   = index;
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
      final isPremium  = PremiumService.instance.isPremium;
      final canRetry   = isPremium && PremiumService.instance.canUseExtraSoulmateGuess();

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
      _showRetryBottomSheet();
    }
  }

  void _showRetryBottomSheet() {
    if (!mounted || _isBottomSheetOpen) return;
    _isBottomSheetOpen = true;
    final guessesLeft  = PremiumService.instance.soulmateGuessesLeft;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Container(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
          decoration: const BoxDecoration(
            color: _kDarkPurple,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36, height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: _kTextSecondary.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Text(
                "Not your soulmate 💔",
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: _kTextPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                guessesLeft > 0
                    ? "You still have $guessesLeft chance${guessesLeft == 1 ? '' : 's'} to find your soulmate 💫"
                    : "No guesses left this month",
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                  color: _kTextSecondary,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Navigator.pop(context);
                    _retryGame();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kRosePink,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    "Try Again",
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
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
      _hasGuessed         = false;
      _selectedIndex      = null;
      _isCorrectGuess     = false;
      _isProcessingGuess  = false;
      _currentPage        = 2;
      _pageValue          = 2.0;
    });
    _pageController.jumpToPage(2);
    _selectionController.reset();
    _centerFocusController.reset();
    _celebrationController.reset();
    _revealController.reset();
    _blurReductionController.reset();
    _backgroundGlowController.reset();
    _introDriftController.reset();
    _carouselHintActive = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _startCarouselHint();
    });
  }

  Future<void> _navigateToHome() async {
    _guessService.startSession();
    if (!mounted) return;
    final userData = await _userService.getCurrentUserData();
    if (!mounted) return;
    final gender = userData?['gender']?.toString() ?? 'female';
    if (!mounted) return;
    AppNavigator.pushReplacementNamed(context, AppRoutes.home, arguments: gender);
  }

  Future<void> _handleLike(AmityProfile profile) async {
    try {
      await _likeService.handleLike(profile.id);
      if (!mounted) return;

      final currentUid = _authService.currentUser?.uid ?? '';
      final matched    = await _matchService.areMatched(currentUid, profile.id);
      if (!mounted) return;

      socialState.like(profile);
      if (matched && !socialState.matchedIds.contains(profile.id)) {
        socialState.like(profile);
      }

      if (mounted) {
        if (matched) {
          try {
            final currentUserData   = await _userService.getCurrentUserData();
            if (!mounted) return;
            final currentUserPhotos = currentUserData?['photos'];
            final currentUserPhoto  = currentUserPhotos is List && currentUserPhotos.isNotEmpty
                ? (currentUserPhotos.first?.toString() ?? '') : '';
            final matchedUserPhoto  = profile.primaryPhotoUrl;

            int?  compatibility;
            bool  isSoulmate             = false;
            bool  shouldShowSoulmatePopup = false;

            try {
              final compatValue = await SoulmateService.getCompatibility(currentUid, profile.id);
              if (!mounted) return;
              compatibility = compatValue;
              if (compatValue >= 90) {
                isSoulmate = true;
                final alreadyShown = await SoulmateService.hasSoulmatePopupBeenShown(currentUid, profile.id);
                if (!mounted) return;
                shouldShowSoulmatePopup = !alreadyShown;
              }
            } catch (e) {
              compatibility = null;
              isSoulmate    = false;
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
                  currentUserPhoto:  currentUserPhoto,
                  matchedUserPhoto:  matchedUserPhoto,
                  matchedUserName:   profile.name,
                  compatibility:     soulmateCompatibility,
                  onStartChat: () {
                    AppNavigator.pop(context);
                    AppNavigator.pushNamed(context, AppRoutes.chatDetail,
                        arguments: ChatDetailArgs(profile: profile));
                  },
                  onContinueBrowsing: () => AppNavigator.pop(context),
                ),
              );
            } else {
              if (!mounted) return;
              await showDialog(
                context: context,
                barrierDismissible: false,
                builder: (context) => MatchPopup(
                  currentUserPhoto:  currentUserPhoto,
                  matchedUserPhoto:  matchedUserPhoto,
                  matchedUserName:   profile.name,
                  currentUserUid:    currentUid,
                  matchedUserUid:    profile.id,
                  onStartChat: () {
                    AppNavigator.pop(context);
                    AppNavigator.pushNamed(context, AppRoutes.chatDetail,
                        arguments: ChatDetailArgs(profile: profile));
                  },
                  onContinueBrowsing: () => AppNavigator.pop(context),
                ),
              );
            }
          } catch (e) {
            if (!mounted) return;
            try {
              final currentUserData   = await _userService.getCurrentUserData();
              if (!mounted) return;
              final currentUserPhotos = currentUserData?['photos'];
              final currentUserPhoto  = currentUserPhotos is List && currentUserPhotos.isNotEmpty
                  ? (currentUserPhotos.first?.toString() ?? '') : '';
              await showDialog(
                context: context,
                barrierDismissible: false,
                builder: (context) => MatchPopup(
                  currentUserPhoto:  currentUserPhoto,
                  matchedUserPhoto:  profile.primaryPhotoUrl,
                  matchedUserName:   profile.name,
                  currentUserUid:    currentUid,
                  matchedUserUid:    profile.id,
                  onStartChat: () {
                    AppNavigator.pop(context);
                    AppNavigator.pushNamed(context, AppRoutes.chatDetail,
                        arguments: ChatDetailArgs(profile: profile));
                  },
                  onContinueBrowsing: () => AppNavigator.pop(context),
                ),
              );
            } catch (_) {}
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Liked"),
            duration: Duration(milliseconds: 1100),
          ));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ));
      }
    }
  }

  void _handlePass(AmityProfile profile) {
    socialState.pass(profile);
    if (mounted) AppNavigator.pop(context);
  }

  @override
  void dispose() {
    _pageController.removeListener(_onPageScroll);
    _pageController.dispose();
    _celebrationController.dispose();
    _revealController.dispose();
    _blurReductionController.dispose();
    _backgroundGlowController.dispose();
    _selectionController.dispose();
    _breathingController.dispose();
    _centerFocusController.dispose();
    _particleController.dispose();
    _ambientController.dispose();
    _cardMotionController.dispose();
    _introDriftController.dispose();
    super.dispose();
  }

  // ── BUILD ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isPremium   = PremiumService.instance.isPremium;
    final guessesLeft = PremiumService.instance.soulmateGuessesLeft;

    return WillPopScope(
      onWillPop: () async {
        if (PremiumService.instance.isPremium) {
          await _navigateToHome();
          return false;
        }
        return true;
      },
      child: Scaffold(
        backgroundColor: _kDeepBlack,
        extendBodyBehindAppBar: true,
        appBar: _CinematicAppBar(onBack: () async {
          if (PremiumService.instance.isPremium) {
            await _navigateToHome();
          } else {
            if (mounted) AppNavigator.pop(context);
          }
        }),
        body: Stack(
          children: [
            // ── Cinematic background ────────────────────────────────────────
            _CinematicBackground(
              breathing:    _breathing,
              ambientGlow:  _ambientGlow,
              backgroundGlow: _backgroundGlow,
              hasGuessedCorrect: _hasGuessed && _isCorrectGuess,
            ),

            // ── Floating particles ──────────────────────────────────────────
            AnimatedBuilder(
              animation: _particleController,
              builder: (_, __) => CustomPaint(
                painter: _ParticlePainter(
                  particles: _particles,
                  progress:  _particleController.value,
                ),
                size: MediaQuery.of(context).size,
              ),
            ),

            // ── Main content ────────────────────────────────────────────────
            SafeArea(
              child: _isLoading
                  ? _buildLoader()
                  : _gameProfiles == null
                      ? _buildErrorCard()
                      : _buildMainContent(isPremium, guessesLeft),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoader() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AmorLoader(),
          SizedBox(height: 20),
          Text(
            'Reading the stars…',
            style: TextStyle(
              color: _kTextSecondary,
              fontSize: 15,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent(bool isPremium, int guessesLeft) {
    final media = MediaQuery.of(context);
    final isCompactHeight = media.size.height < 700;
    final headlineSize = isCompactHeight ? 22.0 : 26.0;
    final sectionHPad = media.size.width < 360 ? 20.0 : 32.0;
    final carouselHeight = (_kCardH + 56) * (isCompactHeight ? 0.92 : 1.0);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: media.size.height -
              media.padding.top -
              media.padding.bottom -
              kToolbarHeight,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: isCompactHeight ? 6 : 12),

            // ── Hero headline ─────────────────────────────────────────────
            Padding(
              padding: EdgeInsets.symmetric(horizontal: sectionHPad),
              child: Column(
                children: [
                  // Eyebrow label
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Container(
                          height: 0.5,
                          color: _kRoseDim.withOpacity(0.5),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'S O U L M A T E   G A M E',
                            style: TextStyle(
                              color: _kRoseDim.withOpacity(0.8),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 2.6,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Container(
                          height: 0.5,
                          color: _kRoseDim.withOpacity(0.5),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: isCompactHeight ? 10 : 14),
                  // Main headline — two lines with gradient
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [_kTextPrimary, _kRoseWhisper],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ).createShader(bounds),
                    child: Text(
                      'One soul among them\nalready chose you.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: headlineSize,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.25,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  SizedBox(height: isCompactHeight ? 6 : 10),
                  Text(
                    'Pick the one you feel the\nstrongest connection with.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _kTextSecondary,
                      fontSize: isCompactHeight ? 12.5 : 13.5,
                      height: 1.55,
                      letterSpacing: 0.15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _GuessCountBadge(isPremium: isPremium, guessesLeft: guessesLeft),
                ],
              ),
            ),

            SizedBox(height: isCompactHeight ? 8 : 12),

            // ── Cinematic carousel ────────────────────────────────────────
            SizedBox(
              height: carouselHeight,
              child: isCompactHeight
                  ? FittedBox(
                      fit: BoxFit.fitHeight,
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        height: _kCardH + 56,
                        width: media.size.width,
                        child: _buildCinematicCarousel(),
                      ),
                    )
                  : _buildCinematicCarousel(),
            ),

            // ── Ambient hint ──────────────────────────────────────────────
            if (!_hasGuessed) ...[
              SizedBox(height: isCompactHeight ? 10 : 14),
              _SwipeExploreHint(
                motion: _cardMotionController,
                showSwipeMotion: _carouselHintActive,
              ),
            ],

            // ── Post-guess banners ────────────────────────────────────────
            if (_hasGuessed && !_isCorrectGuess) ...[
              SizedBox(height: isCompactHeight ? 12 : 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: PremiumWrongBanner(
                  onKeepSwiping: _navigateToHome,
                  missedProfile: _soulmateCandidate,
                ),
              ),
            ],

            if (_hasGuessed && _isCorrectGuess && _soulmateCandidate != null) ...[
              SizedBox(height: isCompactHeight ? 14 : 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: FadeTransition(
                  opacity: _revealOpacity,
                  child: SuccessSelectionBanner(
                    profile: _soulmateCandidate!,
                    onLike:  () => _handleLike(_soulmateCandidate!),
                    onPass:  () => _handlePass(_soulmateCandidate!),
                  ),
                ),
              ),
            ],

            SizedBox(height: isCompactHeight ? 20 : 32),

            // ── Privacy footer ────────────────────────────────────────────
            Padding(
              padding: EdgeInsets.only(
                bottom: 28 + media.padding.bottom,
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 15,
                    color: _kTextSecondary.withOpacity(0.35),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'This game is 100% private and secure.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _kTextSecondary.withOpacity(0.45),
                      fontSize: 11.5,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Your choice is only visible to you.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _kTextSecondary.withOpacity(0.3),
                      fontSize: 11,
                      letterSpacing: 0.1,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Cinematic carousel ─────────────────────────────────────────────────────
  Widget _buildCinematicCarousel() {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _introDriftController,
        _cardMotionController,
        _breathingController,
        _celebrationController,
        _revealController,
        _blurReductionController,
        _selectionController,
      ]),
      builder: (context, _) {
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => _stopCarouselHint(),
          child: PageView(
            controller: _pageController,
            padEnds: false,
            onPageChanged: (page) {
              if (!_hasGuessed) {
                setState(() => _currentPage = page);
                HapticFeedback.selectionClick();
              }
            },
            physics: _hasGuessed
                ? const NeverScrollableScrollPhysics()
                : const _SmoothPagePhysics(),
            children: List.generate(5, (index) => _buildCarouselCard(index)),
          ),
        );
      },
    );
  }

  Widget _buildCarouselCard(int index) {
    final profile = _gameProfiles![index];
    final visualPage = _pageValue + _introPageNudge;
    final distFromCenter = (visualPage - index).abs();
    final isCenter = (_pageValue - index).abs() < 0.5;
    final isSelected = _selectedIndex == index;
    final isRevealed = _hasGuessed && isSelected && _isCorrectGuess;
    final isWrong = _hasGuessed && isSelected && !_isCorrectGuess;
    final isBlurred = _hasGuessed && !isSelected;

    // Issue #3: side cards shrink less — 0.90 → 1.0 (was 0.82)
    final scale = lerpDouble(0.90, 1.0,
        (1.0 - distFromCenter.clamp(0.0, 1.0)).clamp(0.0, 1.0))!;

    double blurSigma;
    if (isRevealed) {
      blurSigma = 18.0 * (1.0 - _blurReduction.value);
    } else if (isWrong) {
      blurSigma = 0.0;
    } else if (isBlurred) {
      blurSigma = 22.0;
    } else {
      blurSigma = (distFromCenter * 16.0).clamp(0.0, 22.0);
    }

    final dimOpacity = isBlurred
        ? 0.35
        : lerpDouble(0.55, 1.0, (1.0 - distFromCenter).clamp(0.0, 1.0))!;

    // Issue #6: center card breathing scale — subtle 1.0 ↔ 1.012
    final centerBreath = isCenter && !_hasGuessed
        ? 1.0 + 0.012 * _breathing.value
        : 1.0;

    // ── Cinematic depth: pull side cards inward toward center ─────────────────
    // This breaks the isolated PageView look and creates the stacked layered
    // composition — left card shifts right, right card shifts left.
    // Applied only before a guess; frozen after selection for clarity.
    final introFan = (_hasGuessed || !_carouselHintActive)
        ? 0.0
        : _introDrift.value * (index - _pageValue) * 11.0;
    final double inwardPull = (!_hasGuessed && !isCenter)
        ? distFromCenter.clamp(0.0, 1.2) * 22.0
        : 0.0;
    final motionPhase = _cardMotionController.value * 2 * pi + index * 0.55;
    final hintSway = (!_carouselHintActive || _hasGuessed || distFromCenter > 1.05)
        ? 0.0
        : sin(motionPhase) *
            (isCenter ? 6.0 : 12.0) *
            (index < _pageValue ? 1.0 : -1.0);
    final double horizontalShift =
        (index < visualPage ? inwardPull : -inwardPull) + introFan + hintSway;

    return Transform.translate(
      offset: Offset(horizontalShift, 0),
      child: GestureDetector(
      onTap: () {
        if (_isProcessingGuess || _hasGuessed) return;
        if (isCenter || _currentPage == index) {
          HapticFeedback.mediumImpact();
          _handleGuess(index);
        } else {
          HapticFeedback.selectionClick();
          _pageController.animateToPage(
            index,
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
          );
        }
      },
      child: Transform.scale(
        scale: scale * centerBreath,
        alignment: Alignment.center,
        child: Opacity(
          opacity: isWrong ? 0.38 : (isBlurred ? dimOpacity : 1.0),
          child: _CinematicCard(
            profile: profile,
            cardIndex: index,
            isCenter: isCenter,
            isSelected: isSelected,
            isRevealed: isRevealed,
            isWrong: isWrong,
            blurSigma: blurSigma,
            celebrationScale: _celebrationScale,
            revealOpacity: _revealOpacity,
            distFromCenter: distFromCenter,
            cardMotion: _cardMotionController,
            motionActive: _cardMotionStarted && _carouselHintActive,
          ),
        ),
      ),
    ), // GestureDetector
    ); // Transform.translate
  }

  // ── Error card ─────────────────────────────────────────────────────────────
  Widget _buildErrorCard() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: _kDarkPurple,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _kRosePink.withOpacity(0.15), width: 1.0),
            boxShadow: [
              BoxShadow(
                color: _kRosePink.withOpacity(0.08),
                blurRadius: 40,
                spreadRadius: 4,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.favorite_outline_rounded, size: 44,
                  color: _kRosePink.withOpacity(0.6)),
              const SizedBox(height: 16),
              const Text(
                'No rare destiny detected right now.',
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _kTextPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Keep swiping… something magical might appear soon.',
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _kTextSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: () {
                  _guessService.startSession();
                  AppNavigator.pop(context);
                },
                icon:  const Icon(Icons.arrow_back_rounded),
                label: const Text('Continue Browsing'),
                style: FilledButton.styleFrom(
                  backgroundColor: _kRosePink,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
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
    );
  }
}

// ─── Cinematic AppBar ──────────────────────────────────────────────────────────
class _CinematicAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _CinematicAppBar({required this.onBack});
  final VoidCallback onBack;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation:       0,
      leadingWidth:    64,
      leading: GestureDetector(
        onTap: onBack,
        child: Container(
          margin: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.07),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: const Icon(Icons.arrow_back_ios_new_rounded,
              color: _kTextPrimary, size: 18),
        ),
      ),
      actions: [
        // Guesses badge — top right like reference screenshot
        Container(
          margin: const EdgeInsets.only(right: 16, top: 8, bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_kRosePink, _kRoseDim],
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: _kRosePink.withOpacity(0.35),
                blurRadius: 12,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.favorite_rounded, color: Colors.white, size: 14),
              const SizedBox(width: 5),
              Text(
                '${PremiumService.instance.soulmateGuessesLeft}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Cinematic Background ──────────────────────────────────────────────────────
class _CinematicBackground extends StatelessWidget {
  const _CinematicBackground({
    required this.breathing,
    required this.ambientGlow,
    required this.backgroundGlow,
    required this.hasGuessedCorrect,
  });

  final Animation<double> breathing;
  final Animation<double> ambientGlow;
  final Animation<double> backgroundGlow;
  final bool hasGuessedCorrect;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([breathing, ambientGlow, backgroundGlow]),
      builder: (_, __) {
        final correctBoost = hasGuessedCorrect ? backgroundGlow.value * 0.15 : 0.0;
        return Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0.0, -0.2),
              radius: 1.4,
              colors: [
                _kMidnightPlum,
                _kDarkPurple,
                _kDeepBlack,
              ],
            ),
          ),
          child: Stack(
            children: [
              // Top wine glow
              Positioned(
                top: -80, left: -60,
                child: Container(
                  width: 320, height: 320,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _kWineGlow.withOpacity(
                            0.11 + 0.04 * ambientGlow.value + correctBoost),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              // Bottom right glow
              Positioned(
                bottom: -60, right: -40,
                child: Container(
                  width: 260, height: 260,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _kRosePink.withOpacity(
                            0.05 + 0.03 * breathing.value + correctBoost),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              // Center subtle vignette
              Container(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.center,
                    radius: 0.9,
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(0.45),
                    ],
                    stops: const [0.55, 1.0],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─── Cinematic Card ────────────────────────────────────────────────────────────
class _CinematicCard extends StatefulWidget {
  const _CinematicCard({
    required this.profile,
    required this.cardIndex,
    required this.isCenter,
    required this.isSelected,
    required this.isRevealed,
    required this.isWrong,
    required this.blurSigma,
    required this.celebrationScale,
    required this.revealOpacity,
    required this.distFromCenter,
    required this.cardMotion,
    required this.motionActive,
  });

  final AmityProfile      profile;
  final int               cardIndex;
  final bool              isCenter;
  final bool              isSelected;
  final bool              isRevealed;
  final bool              isWrong;
  final double            blurSigma;
  final Animation<double> celebrationScale;
  final Animation<double> revealOpacity;
  final double            distFromCenter;
  final Animation<double> cardMotion;
  final bool              motionActive;

  @override
  State<_CinematicCard> createState() => _CinematicCardState();
}

class _CinematicCardState extends State<_CinematicCard>
    with TickerProviderStateMixin {
  late AnimationController _heartController;
  late AnimationController _pulseController;
  late AnimationController _shakeController;
  late AnimationController _tapController;

  late Animation<double> _heartScale;
  late Animation<double> _pulseOpacity;
  late Animation<double> _shakeX;
  late Animation<double> _tapScale;

  bool _revealFired = false;

  double get _motionPhase =>
      widget.cardMotion.value + widget.cardIndex * 0.18;

  // Float: side cards 2.2px, center card 1.0px — entire carousel feels alive.
  // Center uses a slower phase offset to differentiate from side movement.
  double get _floatOffset {
    if (!widget.motionActive || widget.isSelected) return 0.0;
    if (widget.isCenter) {
      // Center floats at reduced amplitude with a shifted phase — subtle but alive
      return sin(_motionPhase * 2 * pi + pi * 0.6) * 1.0;
    }
    return sin(_motionPhase * 2 * pi) * 2.2;
  }

  // Swing: 0.010 — barely perceptible, cinematic perfume-ad stillness
  double get _swingAngle =>
      widget.motionActive && !widget.isSelected
          ? sin(_motionPhase * 2 * pi + pi / 4) * 0.010
          : 0.0;

  @override
  void initState() {
    super.initState();

    _heartController = AnimationController(
      duration: const Duration(milliseconds: 460),
      vsync: this,
    );
    _heartScale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.8, end: 1.4), weight: 35),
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
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 0.25), weight: 50),
      TweenSequenceItem(tween: Tween<double>(begin: 0.25, end: 0.0), weight: 50),
    ]).animate(CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut));

    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 120),
      vsync: this,
    );
    _shakeX = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: -3.0), weight: 20),
      TweenSequenceItem(tween: Tween<double>(begin: -3.0, end: 3.0), weight: 40),
      TweenSequenceItem(tween: Tween<double>(begin: 3.0, end: -1.5), weight: 25),
      TweenSequenceItem(tween: Tween<double>(begin: -1.5, end: 0.0), weight: 15),
    ]).animate(CurvedAnimation(parent: _shakeController, curve: Curves.easeInOut));

    _tapController = AnimationController(
      duration: const Duration(milliseconds: 100),
      vsync: this,
    );
    _tapScale = Tween<double>(begin: 1.0, end: 0.97).animate(
      CurvedAnimation(parent: _tapController, curve: Curves.easeOut),
    );

    if (widget.isRevealed) _fireReveal();
  }

  @override
  void didUpdateWidget(_CinematicCard old) {
    super.didUpdateWidget(old);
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
    _tapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        widget.cardMotion, _tapScale, _heartScale, _pulseOpacity, _shakeX,
        widget.celebrationScale, widget.revealOpacity,
      ]),
      builder: (context, _) {
        return Transform.translate(
          offset: Offset(_shakeX.value, _floatOffset),
          child: Transform.rotate(
            angle: _swingAngle,
            child: Transform.scale(
            scale: _tapScale.value,
            child: SizedBox(
              width:  _kCardW,
              height: _kCardH + 56,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  // ── The card itself ──────────────────────────────────────
                  _buildCardFace(),

                  // ── Identity (only after correct reveal) ─────────────────
                  if (widget.isRevealed) ...[
                    const SizedBox(height: 14),
                    FadeTransition(
                      opacity: widget.revealOpacity,
                      child: Column(
                        children: [
                          Text(
                            widget.profile.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _kTextPrimary,
                              fontSize: 17,
                              letterSpacing: 0.2,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            widget.profile.year,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w300,
                              color: _kTextSecondary,
                              fontSize: 13,
                              letterSpacing: 0.1,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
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
    );
  }

  Widget _buildCardFace() {
    // Border glow intensity
    final borderColor = widget.isRevealed
        ? _kRosePink.withOpacity(0.55 + 0.2 * widget.celebrationScale.value)
        : widget.isCenter
            ? _kRosePink.withOpacity(0.30)
            : Colors.white.withOpacity(0.06);

    final borderWidth = widget.isCenter ? 1.8 : 1.0;

    return AnimatedBuilder(
      animation: Listenable.merge([_heartScale, _pulseOpacity, widget.celebrationScale]),
      builder: (context, _) {
        return Container(
          width:  _kCardW,
          height: _kCardH,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_kCardRadius),
            border: Border.all(color: borderColor, width: borderWidth),
            boxShadow: [
              // Base shadow
              BoxShadow(
                color: Colors.black.withOpacity(0.5),
                blurRadius: 30,
                spreadRadius: 2,
                offset: const Offset(0, 12),
              ),
              // Romantic glow for center card
              if (widget.isCenter && !widget.isWrong)
                BoxShadow(
                  color: _kRosePink.withOpacity(
                      0.12 + 0.08 * widget.celebrationScale.value),
                  blurRadius: 40,
                  spreadRadius: 4,
                ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_kCardRadius),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // ── Profile photo ──────────────────────────────────────────
                if (widget.profile.primaryPhotoUrl.isNotEmpty)
                  Image.network(
                    widget.profile.primaryPhotoUrl,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => _buildPhotoFallback(),
                  )
                else
                  _buildPhotoFallback(),

                // ── Blur overlay ───────────────────────────────────────────
                if (widget.blurSigma > 0.2)
                  BackdropFilter(
                    filter: ImageFilter.blur(
                      sigmaX: widget.blurSigma,
                      sigmaY: widget.blurSigma,
                    ),
                    child: Container(color: Colors.transparent),
                  ),

                // ── Cinematic gradient (always) ────────────────────────────
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.08),
                        Colors.black.withOpacity(0.55),
                      ],
                      stops: const [0.4, 1.0],
                    ),
                  ),
                ),

                // ── Reveal overlay ─────────────────────────────────────────
                if (widget.isRevealed) ...[
                  // Pulse burst
                  Container(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 0.85,
                        colors: [
                          _kRosePink.withOpacity(_pulseOpacity.value),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                  // Heart badge (bottom center)
                  Positioned(
                    bottom: 18,
                    left: 0, right: 0,
                    child: Center(
                      child: Transform.scale(
                        scale: _heartScale.value,
                        child: Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [_kRosePink, _kRoseDim],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _kRosePink.withOpacity(
                                    0.45 + 0.15 * widget.celebrationScale.value),
                                blurRadius: 24,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: const Icon(Icons.favorite_rounded,
                              size: 26, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ],

                // ── Wrong overlay ─────────────────────────────────────────
                if (widget.isWrong)
                  Container(
                    color: Colors.red.withOpacity(0.18),
                    alignment: Alignment.center,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.red.withOpacity(0.2),
                        border: Border.all(color: Colors.red.withOpacity(0.5), width: 1.5),
                      ),
                      child: const Icon(Icons.close_rounded,
                          size: 32, color: Colors.red),
                    ),
                  ),

              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPhotoFallback() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_kMidnightPlum, _kDeepBlack],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.person_rounded,
        size: 64,
        color: _kRosePink.withOpacity(0.4),
      ),
    );
  }
}

// ─── Guess count badge ────────────────────────────────────────────────────────
class _GuessCountBadge extends StatelessWidget {
  const _GuessCountBadge({required this.isPremium, required this.guessesLeft});
  final bool isPremium;
  final int  guessesLeft;

  @override
  Widget build(BuildContext context) {
    final label = isPremium
        ? (guessesLeft > 0
            ? '$guessesLeft chance${guessesLeft == 1 ? '' : 's'} remaining'
            : 'No guesses left this month')
        : '1 free guess available';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      decoration: BoxDecoration(
        color: _kRosePink.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kRosePink.withOpacity(0.2), width: 0.8),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: _kRoseWhisper,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

// ─── Swipe / tap hint strip ───────────────────────────────────────────────────
class _SwipeExploreHint extends StatelessWidget {
  const _SwipeExploreHint({
    required this.motion,
    required this.showSwipeMotion,
  });

  final Animation<double> motion;
  final bool showSwipeMotion;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: motion,
      builder: (context, _) {
        final phase = motion.value * 2 * pi;
        final arrowShift = showSwipeMotion ? sin(phase) * 5.0 : 0.0;
        final arrowOpacity =
            showSwipeMotion ? 0.45 + 0.35 * ((sin(phase) + 1) / 2) : 0.35;

        return Column(
          children: [
            if (showSwipeMotion) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Transform.translate(
                    offset: Offset(-arrowShift, 0),
                    child: Icon(
                      Icons.chevron_left_rounded,
                      size: 22,
                      color: _kRoseWhisper.withOpacity(arrowOpacity),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Swipe both ways',
                    style: TextStyle(
                      color: _kRoseWhisper.withOpacity(0.75),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Transform.translate(
                    offset: Offset(arrowShift, 0),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 22,
                      color: _kRoseWhisper.withOpacity(arrowOpacity),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 20,
                    height: 0.4,
                    color: _kTextSecondary.withOpacity(0.25),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      showSwipeMotion
                          ? 'Then tap the one you feel drawn to'
                          : 'Trust your heart. You\'ll know.',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _kTextSecondary.withOpacity(0.6),
                        fontSize: 12,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 20,
                    height: 0.4,
                    color: _kTextSecondary.withOpacity(0.25),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// ─── Particle model ────────────────────────────────────────────────────────────
class _Particle {
  final double x, y, r, speed, phase, opacity;
  const _Particle({
    required this.x, required this.y, required this.r,
    required this.speed, required this.phase, required this.opacity,
  });
}

// ─── Particle painter ─────────────────────────────────────────────────────────
class _ParticlePainter extends CustomPainter {
  const _ParticlePainter({required this.particles, required this.progress});
  final List<_Particle> particles;
  final double          progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    for (final p in particles) {
      final t = (progress + p.phase / (2 * pi)) % 1.0;
      final cy = (p.y - t * p.speed * 60) % 1.0;
      final drift = sin(t * 2 * pi + p.phase) * 0.025;
      final cx = p.x + drift;

      final opacity = p.opacity * (0.6 + 0.4 * sin(t * pi));
      paint.color = _kRoseWhisper.withOpacity(opacity.clamp(0.0, 1.0));
      canvas.drawCircle(
        Offset(cx * size.width, cy * size.height),
        p.r,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter old) => old.progress != progress;
}

// ─── Smooth page physics ──────────────────────────────────────────────────────
class _SmoothPagePhysics extends PageScrollPhysics {
  const _SmoothPagePhysics() : super(parent: const ClampingScrollPhysics());

  @override
  _SmoothPagePhysics applyTo(ScrollPhysics? ancestor) =>
      const _SmoothPagePhysics();

  @override
  SpringDescription get spring => const SpringDescription(
    mass:       80,
    stiffness:  100,
    damping:    1.0,
  );
}