import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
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
const _kCardH         = 315.0;
const _kCardRadius    = 28.0;
const _kViewportFrac  = 0.84;
const _kGlobalBlur    = 16.0; // Global uniform blur constant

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
  int   _currentPage   = 2; 
  double _pageValue    = 2.0;

  // ── Animations ────────────────────────────────────────────────────────────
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

  late AnimationController _particleController;
  late AnimationController _ambientController;
  late Animation<double>   _ambientGlow;

  late AnimationController _cardMotionController;
  bool _cardMotionStarted = false;

  // ── Auto Sway Intro Configuration ─────────────────────────────────────────
  late AnimationController _introDriftController;
  late Animation<double>   _introDrift;
  bool _carouselHintActive = true;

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
    if (mounted) {
      setState(() => _carouselHintActive = false);
    }
    _introDriftController.stop();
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
    _introDriftController.repeat(reverse: true);
  }

  void _precacheCardPhotos(List<AmityProfile> profiles) {
    for (final profile in profiles) {
      final url = profile.primaryPhotoUrl;
      if (url.isNotEmpty) {
        precacheImage(NetworkImage(url), context);
      }
    }
  }

  void _setupAnimations() {
    _celebrationController = AnimationController(duration: const Duration(milliseconds: 1200), vsync: this);
    _revealController = AnimationController(duration: const Duration(milliseconds: 800), vsync: this);
    _blurReductionController = AnimationController(duration: const Duration(milliseconds: 600), vsync: this);
    _backgroundGlowController = AnimationController(duration: const Duration(milliseconds: 2000), vsync: this);
    _selectionController = AnimationController(duration: const Duration(milliseconds: 500), vsync: this);
    _breathingController = AnimationController(duration: const Duration(seconds: 4), vsync: this)..repeat(reverse: true);
    _centerFocusController = AnimationController(duration: const Duration(milliseconds: 450), vsync: this);
    _particleController = AnimationController(duration: const Duration(seconds: 20), vsync: this)..repeat();
    _ambientController = AnimationController(duration: const Duration(seconds: 6), vsync: this)..repeat(reverse: true);
    _cardMotionController = AnimationController(duration: const Duration(milliseconds: 5500), vsync: this)..repeat(reverse: true);
    _cardMotionStarted = true;

    // Smooth linear/sine horizontal swing matching normal card swipe paths
    _introDriftController = AnimationController(duration: const Duration(milliseconds: 2200), vsync: this);
    _introDrift = Tween<double>(begin: -18.0, end: 18.0).animate(
      CurvedAnimation(parent: _introDriftController, curve: Curves.easeInOutSine),
    );

    _celebrationScale = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _celebrationController, curve: Curves.elasticOut));
    _revealOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _revealController, curve: Curves.easeOutCubic));
    _blurReduction = Tween<double>(begin: 1.0, end: 0.0).animate(CurvedAnimation(parent: _blurReductionController, curve: Curves.easeOutCubic));
    _backgroundGlow = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _backgroundGlowController, curve: Curves.easeOutCubic));
    _selectionScale = Tween<double>(begin: 1.0, end: 1.12).animate(CurvedAnimation(parent: _selectionController, curve: Curves.easeOutCubic));
    _selectionOpacity = Tween<double>(begin: 1.0, end: 0.3).animate(CurvedAnimation(parent: _selectionController, curve: Curves.easeOutCubic));
    _breathing = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _breathingController, curve: Curves.easeInOut));
    _ambientGlow = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _ambientController, curve: Curves.easeInOut));
  }

  Future<void> _loadGameData() async {
    try {
      final canPlay = await _guessService.isEligible();
      if (!mounted) return;

      if (!canPlay) {
        setState(() {
          _isLoading = false;
          _gameProfiles = null;
        });
        return;
      }

      final profiles = await _guessService.prepareGameData(destinyProfileId: widget.destinyProfileId);
      if (!mounted) return;

      if (profiles == null || profiles.length != 5) {
        setState(() { _isLoading = false; _gameProfiles = null; });
        return;
      }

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
    } catch (e) {
      if (mounted) {
        setState(() { _isLoading = false; _gameProfiles = null; });
      }
    }
  }

Future<void> _handleGuess(int index) async {
  if (_isProcessingGuess ||
      _hasGuessed ||
      _isLoading ||
      _gameProfiles == null ||
      index >= _gameProfiles!.length) {
    return;
  }

  _isProcessingGuess = true;
  _stopCarouselHint();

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
    await Future.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;

    await _guessService.handleWrongGuess();
    if (!mounted) return;

    // Do NOT open paywall automatically.
    // PremiumWrongBanner will be shown below the cards.
    // User must tap Unlock to open the paywall.
    _isProcessingGuess = false;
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
                  style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(color: _kTextSecondary),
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
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: const Text("Try Again", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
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
    if (!mounted) return;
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
    final userData = await _userService.getCurrentUserData();
    if (!mounted) return;
    final gender = userData?['gender']?.toString() ?? 'female';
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
      
      if (matched) {
        final currentUserData   = await _userService.getCurrentUserData();
        if (!mounted) return;
        final currentUserPhotos = currentUserData?['photos'];
        final currentUserPhoto  = currentUserPhotos is List && currentUserPhotos.isNotEmpty
            ? (currentUserPhotos.first?.toString() ?? '') : '';
        
        int? compatibility;
        bool isSoulmate = false;

        try {
          final compatValue = await SoulmateService.getCompatibility(currentUid, profile.id);
          if (mounted) {
            compatibility = compatValue;
            isSoulmate = compatValue >= 90;
          }
        } catch (_) {}

        if (!mounted) return;

        if (isSoulmate) {
          await SoulmateService.markSoulmatePopupAsShown(currentUid, profile.id);
          if (!mounted) return;
          
          if (context.mounted) {
            await showDialog(
              context: context,
              barrierDismissible: false,
              builder: (ctx) => SoulmatePopup(
                currentUserPhoto:  currentUserPhoto,
                matchedUserPhoto:  profile.primaryPhotoUrl,
                matchedUserName:   profile.name,
                compatibility:     compatibility ?? 90,
                onStartChat: () {
                  Navigator.pop(ctx);
                  AppNavigator.pushNamed(context, AppRoutes.chatDetail, arguments: ChatDetailArgs(profile: profile));
                },
                onContinueBrowsing: () => Navigator.pop(ctx),
              ),
            );
          }
        } else {
          if (context.mounted) {
            await showDialog(
              context: context,
              barrierDismissible: false,
              builder: (ctx) => MatchPopup(
                currentUserPhoto:  currentUserPhoto,
                matchedUserPhoto:  profile.primaryPhotoUrl,
                matchedUserName:   profile.name,
                currentUserUid:    currentUid,
                matchedUserUid:    profile.id,
                onStartChat: () {
                  Navigator.pop(ctx);
                  AppNavigator.pushNamed(context, AppRoutes.chatDetail, arguments: ChatDetailArgs(profile: profile));
                },
                onContinueBrowsing: () => Navigator.pop(ctx),
              ),
            );
          }
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Liked"),
          duration: Duration(milliseconds: 1100),
        ));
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
    if (mounted) Navigator.of(context).pop();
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

  @override
  Widget build(BuildContext context) {
    final isPremium   = PremiumService.instance.isPremium;
    final guessesLeft = PremiumService.instance.soulmateGuessesLeft;

    return PopScope(
      canPop: !isPremium,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (isPremium && mounted) {
          await _navigateToHome();
        }
      },
      child: Scaffold(
        backgroundColor: _kDeepBlack,
        extendBodyBehindAppBar: true,
        appBar: _CinematicAppBar(onBack: () async {
          if (PremiumService.instance.isPremium) {
            await _navigateToHome();
          } else {
            if (mounted) Navigator.of(context).pop();
          }
        }),
        body: Stack(
          children: [
            _CinematicBackground(
              breathing:    _breathing,
              ambientGlow:  _ambientGlow,
              backgroundGlow: _backgroundGlow,
              hasGuessedCorrect: _hasGuessed && _isCorrectGuess,
            ),
            AnimatedBuilder(
              animation: _particleController,
              builder: (context, _) => CustomPaint(
                painter: _ParticlePainter(
                  particles: _particles,
                  progress:  _particleController.value,
                ),
                size: MediaQuery.of(context).size,
              ),
            ),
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
            style: TextStyle(color: _kTextSecondary, fontSize: 15, letterSpacing: 0.6),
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
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: media.size.height - media.padding.top - media.padding.bottom - kToolbarHeight,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: isCompactHeight ? 6 : 12),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: sectionHPad),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(child: Container(height: 0.5, color: _kRoseDim.withOpacity(0.5))),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'S O U L M A T E   G A M E',
                            style: TextStyle(color: _kRoseDim.withOpacity(0.8), fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 2.6),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(child: Container(height: 0.5, color: _kRoseDim.withOpacity(0.5))),
                    ],
                  ),
                  SizedBox(height: isCompactHeight ? 10 : 14),
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [_kTextPrimary, _kRoseWhisper],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ).createShader(bounds),
                    child: Text(
                      'One soul among them\nis made for you.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: headlineSize, fontWeight: FontWeight.w700, color: Colors.white, height: 1.25, letterSpacing: -0.3),
                    ),
                  ),
                  SizedBox(height: isCompactHeight ? 6 : 10),
                  Text(
                    'Pick the one you feel the\nstrongest connection with.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _kTextSecondary, fontSize: isCompactHeight ? 12.5 : 13.5, height: 1.55),
                  ),
                  const SizedBox(height: 6),
                  _GuessCountBadge(isPremium: isPremium, guessesLeft: guessesLeft),
                ],
              ),
            ),
            SizedBox(height: isCompactHeight ? 8 : 12),
            SizedBox(
              height: carouselHeight,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return isCompactHeight
                      ? FittedBox(
                          fit: BoxFit.fitHeight,
                          alignment: Alignment.topCenter,
                          child: SizedBox(
                            height: _kCardH + 56,
                            width: media.size.width,
                            child: _buildCinematicCarousel(constraints.maxWidth),
                          ),
                        )
                      : _buildCinematicCarousel(constraints.maxWidth);
                },
              ),
            ),
            if (!_hasGuessed) ...[
              SizedBox(height: isCompactHeight ? 10 : 14),
              _SwipeExploreHint(motion: _cardMotionController, showSwipeMotion: _carouselHintActive),
            ],
            if (_hasGuessed && !_isCorrectGuess) ...[
              SizedBox(height: isCompactHeight ? 12 : 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: PremiumWrongBanner(onKeepSwiping: _navigateToHome, missedProfile: _soulmateCandidate),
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
            Padding(
              padding: EdgeInsets.only(bottom: 28 + media.padding.bottom),
              child: Column(
                children: [
                  Icon(Icons.lock_outline_rounded, size: 15, color: _kTextSecondary.withOpacity(0.35)),
                  const SizedBox(height: 6),
                  Text('This game is 100% private and secure.', textAlign: TextAlign.center, style: TextStyle(color: _kTextSecondary.withOpacity(0.45), fontSize: 11.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCinematicCarousel(double maxWidth) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _introDriftController, _cardMotionController, _breathingController,
        _celebrationController, _revealController, _blurReductionController, _selectionController,
      ]),
      builder: (context, _) {
        return Listener(
          behavior: HitTestBehavior.translucent,
          // Kill auto-sway hint instantly when the user drops their finger
          onPointerDown: (_) => _stopCarouselHint(),
          child: PageView.builder(
            controller: _pageController,
            itemCount: 5,
            padEnds: false,
            onPageChanged: (page) {
              if (!_hasGuessed) {
                setState(() => _currentPage = page);
                HapticFeedback.selectionClick();
              }
            },
            physics: _hasGuessed ? const NeverScrollableScrollPhysics() : const _SmoothPagePhysics(),
            itemBuilder: (context, index) => _buildCarouselCard(index, maxWidth),
          ),
        );
      },
    );
  }

  Widget _buildCarouselCard(int index, double maxWidth) {
    final profile = _gameProfiles![index];
    final visualPage = _pageValue;
    final distFromCenter = (visualPage - index).abs();
    final isCenter = (_pageValue - index).abs() < 0.5;
    final isSelected = _selectedIndex == index;
    final isRevealed = _hasGuessed && isSelected && _isCorrectGuess;
    final isWrong = _hasGuessed && isSelected && !_isCorrectGuess;
    final isBlurred = _hasGuessed && !isSelected;

    final targetCardWidth = maxWidth * _kViewportFrac * 0.9;
    final scale = lerpDouble(0.90, 1.0, (1.0 - distFromCenter.clamp(0.0, 1.0)).clamp(0.0, 1.0))!;

    // Uniform blur logic everywhere until a correct reveal happens[cite: 1]
    double blurSigma = isRevealed 
        ? _kGlobalBlur * (1.0 - _blurReduction.value) 
        : _kGlobalBlur;

    final dimOpacity = isBlurred ? 0.35 : lerpDouble(0.55, 1.0, (1.0 - distFromCenter).clamp(0.0, 1.0))!;
    final centerBreath = isCenter && !_hasGuessed ? 1.0 + 0.012 * _breathing.value : 1.0;

    // Apply the auto swing translation to simulate natural swipe feedback before touch
    final double automaticSway = _carouselHintActive ? _introDrift.value : 0.0;
    final double inwardPull = (!_hasGuessed && !isCenter) ? distFromCenter.clamp(0.0, 1.2) * 22.0 : 0.0;
    final double horizontalShift = (index < visualPage ? inwardPull : -inwardPull) + automaticSway;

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
            _pageController.animateToPage(index, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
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
              motionActive: _cardMotionStarted,
              allocatedWidth: targetCardWidth,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorCard() {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: _kDarkPurple,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _kRosePink.withOpacity(0.15)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.favorite_outline_rounded, size: 44, color: _kRosePink.withOpacity(0.6)),
            const SizedBox(height: 16),
            const Text('No rare destiny detected right now.', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: _kTextPrimary)),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: () {
                _guessService.startSession();
                if (mounted) Navigator.of(context).pop();
              },
              icon:  const Icon(Icons.arrow_back_rounded),
              label: const Text('Continue Browsing'),
              style: FilledButton.styleFrom(backgroundColor: _kRosePink, foregroundColor: Colors.white),
            ),
          ],
        ),
      ),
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
          child: const Icon(Icons.arrow_back_ios_new_rounded, color: _kTextPrimary, size: 18),
        ),
      ),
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
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0.0, -0.2),
              radius: 1.4,
              colors: [_kMidnightPlum, _kDarkPurple, _kDeepBlack],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                top: -80, left: -60,
                child: Container(
                  width: 320, height: 320,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _kWineGlow.withOpacity(0.11 + 0.04 * ambientGlow.value + correctBoost),
                        Colors.transparent,
                      ],
                    ),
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
    required this.allocatedWidth,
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
  final double            allocatedWidth;

  @override
  State<_CinematicCard> createState() => _CinematicCardState();
}

class _CinematicCardState extends State<_CinematicCard> with TickerProviderStateMixin {
  late AnimationController _heartController;
  late AnimationController _pulseController;
  late AnimationController _shakeController;
  late AnimationController _tapController;

  late Animation<double> _heartScale;
  late Animation<double> _pulseOpacity;
  late Animation<double> _shakeX;
  late Animation<double> _tapScale;

  bool _revealFired = false;

  double get _motionPhase => widget.cardMotion.value + widget.cardIndex * 0.18;

  double get _floatOffset {
    if (!widget.motionActive || widget.isSelected) return 0.0;
    return widget.isCenter ? sin(_motionPhase * 2 * pi + pi * 0.6) * 1.0 : sin(_motionPhase * 2 * pi) * 2.2;
  }

  double get _swingAngle => widget.motionActive && !widget.isSelected ? sin(_motionPhase * 2 * pi + pi / 4) * 0.010 : 0.0;

  @override
  void initState() {
    super.initState();

    _heartController = AnimationController(duration: const Duration(milliseconds: 460), vsync: this);
    _heartScale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.8, end: 1.4), weight: 35),
      TweenSequenceItem(tween: Tween<double>(begin: 1.4, end: 1.0).chain(CurveTween(curve: Curves.elasticOut)), weight: 65),
    ]).animate(_heartController);

    _pulseController = AnimationController(duration: const Duration(milliseconds: 300), vsync: this);
    _pulseOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 0.25), weight: 50),
      TweenSequenceItem(tween: Tween<double>(begin: 0.25, end: 0.0), weight: 50),
    ]).animate(CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut));

    _shakeController = AnimationController(duration: const Duration(milliseconds: 120), vsync: this);
    _shakeX = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: -3.0), weight: 20),
      TweenSequenceItem(tween: Tween<double>(begin: -3.0, end: 3.0), weight: 40),
    ]).animate(CurvedAnimation(parent: _shakeController, curve: Curves.easeInOut));

    _tapController = AnimationController(duration: const Duration(milliseconds: 100), vsync: this);
    _tapScale = Tween<double>(begin: 1.0, end: 0.97).animate(CurvedAnimation(parent: _tapController, curve: Curves.easeOut));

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
      animation: Listenable.merge([widget.cardMotion, _tapScale, _shakeX, widget.revealOpacity]),
      builder: (context, _) {
        return Transform.translate(
          offset: Offset(_shakeX.value, _floatOffset),
          child: Transform.rotate(
            angle: _swingAngle,
            child: Transform.scale(
              scale: _tapScale.value,
              child: SizedBox(
                width:  widget.allocatedWidth,
                height: _kCardH + 56,
                child: Column(
                  children: [
                    _buildCardFace(),
                    if (widget.isRevealed) ...[
                      const SizedBox(height: 14),
                      FadeTransition(
                        opacity: widget.revealOpacity,
                        child: Text(
                          widget.profile.name,
                          style: const TextStyle(fontWeight: FontWeight.w700, color: _kTextPrimary, fontSize: 17),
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
    );
  }

  Widget _buildCardFace() {
    final borderColor = widget.isRevealed ? _kRosePink : (widget.isCenter ? _kRosePink.withOpacity(0.3) : Colors.white.withOpacity(0.06));

    return Container(
      width:  widget.allocatedWidth,
      height: _kCardH,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_kCardRadius),
        border: Border.all(color: borderColor, width: widget.isCenter ? 1.8 : 1.0),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_kCardRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (widget.profile.primaryPhotoUrl.isNotEmpty)
              Image.network(widget.profile.primaryPhotoUrl, fit: BoxFit.cover, gaplessPlayback: true)
            else
              Container(color: _kMidnightPlum),
            if (widget.blurSigma > 0.2)
              BackdropFilter(
                filter: ImageFilter.blur(sigmaX: widget.blurSigma, sigmaY: widget.blurSigma),
                child: Container(color: Colors.transparent),
              ),
            if (widget.isWrong) Container(color: Colors.red.withOpacity(0.18)),
          ],
        ),
      ),
    );
  }
}

// ─── Supporting Models & Painters ───────────────────────────────────────────
class _GuessCountBadge extends StatelessWidget {
  const _GuessCountBadge({required this.isPremium, required this.guessesLeft});
  final bool isPremium;
  final int  guessesLeft;

  @override
  Widget build(BuildContext context) {
    return Text(isPremium ? '$guessesLeft chances remaining' : '1 free guess available', style: const TextStyle(color: _kRoseWhisper));
  }
}

class _SwipeExploreHint extends StatelessWidget {
  const _SwipeExploreHint({required this.motion, required this.showSwipeMotion});
  final Animation<double> motion;
  final bool showSwipeMotion;
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _Particle {
  final double x, y, r, speed, phase, opacity;
  const _Particle({required this.x, required this.y, required this.r, required this.speed, required this.phase, required this.opacity});
}

class _ParticlePainter extends CustomPainter {
  final List<_Particle> particles;
  final double progress;
  const _ParticlePainter({required this.particles, required this.progress});
  @override
  void paint(Canvas canvas, Size size) {}
  @override
  bool shouldRepaint(_ParticlePainter old) => old.progress != progress;
}

class _SmoothPagePhysics extends PageScrollPhysics {
  const _SmoothPagePhysics() : super(parent: const ClampingScrollPhysics());
  @override
  _SmoothPagePhysics applyTo(ScrollPhysics? ancestor) => const _SmoothPagePhysics();
}