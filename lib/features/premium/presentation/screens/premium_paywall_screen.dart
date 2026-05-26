import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../services/monetization_analytics_service.dart';
import '../../services/subscription_service.dart';

class PremiumPaywallScreen extends StatefulWidget {
  const PremiumPaywallScreen({super.key});

  @override
  State<PremiumPaywallScreen> createState() => _PremiumPaywallScreenState();
}

class _PremiumPaywallScreenState extends State<PremiumPaywallScreen>
    with TickerProviderStateMixin {
  // ── Master animation controller (page-in stagger) ─────────────────────────
  late final AnimationController _masterCtrl;

  // ── Floating sparkle particles ─────────────────────────────────────────────
  late final AnimationController _particleCtrl;

  // ── CTA shimmer sweep ──────────────────────────────────────────────────────
  late final AnimationController _shimmerCtrl;

  // ── Ambient glow pulse ─────────────────────────────────────────────────────
  late final AnimationController _glowCtrl;

  // ── Per-element staggered curves ──────────────────────────────────────────
  late final Animation<double> _badgeFade;
  late final Animation<Offset> _badgeSlide;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<double> _titleFade;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _subtitleFade;
  late final Animation<double> _cardFade;
  late final Animation<Offset> _cardSlide;
  late final List<Animation<double>> _featureFades;
  late final List<Animation<Offset>> _featureSlides;
  late final Animation<double> _securityFade;
  late final Animation<double> _ctaScale;
  late final Animation<double> _ctaFade;

  // ── Sparkle particle data ──────────────────────────────────────────────────
  late final List<_Particle> _particles;

  final SubscriptionService _subscriptions = SubscriptionService.instance;

  static const _fallbackMonthlyPrice = '₹89';

  String _monthlyPrice = _fallbackMonthlyPrice;
  bool _isLoadingOfferings = true;
  bool _isPurchasing = false;
  bool _isRestoring = false;

  bool get _isBusy => _isPurchasing || _isRestoring;

  static const _pink = Color(0xFFFF3FA4);
  static const _purple = Color(0xFFB26DFF);
  static const _bg = Color(0xFF050510);

  /// Scroll padding so content clears the pinned bottom CTA bar.
  static const _stickyBottomReserve = 168.0;

  final _features = const [
    _Feature(
      title: 'See who liked you',
      subtitle: 'Know your admirers instantly',
      emoji: '♡',
    ),
    _Feature(
      title: 'Extra soulmate guesses',
      subtitle: 'More chances to find your destiny',
      emoji: '✦',
    ),
    _Feature(
      title: '10 Sparks every month',
      subtitle: 'Start conversations that matter',
      emoji: '🏹',
    ),
    _Feature(
      title: 'Profile Boost',
      subtitle: 'Get discovered by more compatible people',
      emoji: '🚀',
    ),
  ];

  @override
  void initState() {
    super.initState();

    _generateParticles();

    // ── Master controller: 1.8 s page-in ──────────────────────────────────
    _masterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    // ── Particle drift: infinite loop ─────────────────────────────────────
    _particleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();

    // ── Shimmer sweep: 2.4 s loop ─────────────────────────────────────────
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();

    // ── Glow pulse: 2.6 s loop ────────────────────────────────────────────
    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);

    // ── Build staggered animations ─────────────────────────────────────────
    _badgeFade = _fade(0.00, 0.18);
    _badgeSlide = _slide(0.00, 0.18, begin: const Offset(0, -0.4));

    _logoScale = CurvedAnimation(
      parent: _masterCtrl,
      curve: const Interval(0.10, 0.38, curve: Curves.elasticOut),
    );
    _logoFade = _fade(0.10, 0.28);

    _titleFade = _fade(0.22, 0.40);
    _titleSlide = _slide(0.22, 0.40, begin: const Offset(0, 0.3));

    _subtitleFade = _fade(0.30, 0.48);

    _cardFade = _fade(0.38, 0.56);
    _cardSlide = _slide(0.38, 0.56, begin: const Offset(0, 0.25));

    _featureFades = List.generate(
      _features.length,
      (i) => _fade(0.48 + i * 0.07, 0.62 + i * 0.07),
    );
    _featureSlides = List.generate(
      _features.length,
      (i) => _slide(0.48 + i * 0.07, 0.62 + i * 0.07,
          begin: const Offset(0.18, 0)),
    );

    _securityFade = _fade(0.78, 0.92);

    _ctaFade = _fade(0.84, 0.98);
    _ctaScale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _masterCtrl,
        curve: const Interval(0.84, 1.0, curve: Curves.easeOutBack),
      ),
    );

    _masterCtrl.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _trackPaywallOpened();
      _loadOfferings();
    });
  }

  void _trackPaywallOpened() {
    final args = ModalRoute.of(context)?.settings.arguments;
    final source = args is String ? args : 'general';
    MonetizationAnalyticsService.instance.logPaywallOpened(source: source);
  }

  Future<void> _loadOfferings() async {
    if (!_subscriptions.isConfigured) {
      if (mounted) setState(() => _isLoadingOfferings = false);
      return;
    }

    try {
      final offerings = await _subscriptions.fetchOfferings();
      final price = _monthlyPriceFromOfferings(offerings);
      if (!mounted) return;
      setState(() {
        if (price != null && price.isNotEmpty) {
          _monthlyPrice = price;
        }
        _isLoadingOfferings = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingOfferings = false);
    }
  }

  String? _monthlyPriceFromOfferings(Offerings offerings) {
    final offering = offerings.getOffering(SubscriptionService.offeringId) ??
        offerings.current ??
        _offeringWithMonthlyPackage(offerings);

    if (offering == null) return null;

    for (final packageId in <String>[
      SubscriptionService.monthlyPackageId,
      SubscriptionService.revenueCatMonthlyPackageId,
    ]) {
      final package = offering.getPackage(packageId);
      if (package != null) return package.storeProduct.priceString;
    }

    final monthlySlot = offering.monthly;
    if (monthlySlot != null) return monthlySlot.storeProduct.priceString;

    for (final package in offering.availablePackages) {
      if (package.packageType == PackageType.monthly) {
        return package.storeProduct.priceString;
      }
    }

    return null;
  }

  Offering? _offeringWithMonthlyPackage(Offerings offerings) {
    for (final offering in offerings.all.values) {
      if (offering.getPackage(SubscriptionService.monthlyPackageId) != null ||
          offering.getPackage(SubscriptionService.revenueCatMonthlyPackageId) !=
              null ||
          offering.monthly != null) {
        return offering;
      }
    }
    return offerings.all.values.isEmpty ? null : offerings.all.values.first;
  }

  Future<void> _onUpgradeTap() async {
    if (_isBusy) return;

    HapticFeedback.lightImpact();

    if (!_subscriptions.isConfigured) {
      _showMessage('Subscriptions are unavailable right now.');
      return;
    }

    setState(() => _isPurchasing = true);
    try {
      final result = await _subscriptions.purchaseMonthly();
      if (!mounted) return;

      switch (result) {
        case SubscriptionPurchaseSuccess():
          await _showPremiumUnlockedAndPop();
        case SubscriptionPurchaseCancelled():
          break;
        case SubscriptionPurchaseFailed(:final message):
          _showMessage(message);
      }
    } finally {
      if (mounted) setState(() => _isPurchasing = false);
    }
  }

  Future<void> _onRestoreTap() async {
    if (_isBusy) return;

    HapticFeedback.selectionClick();

    if (!_subscriptions.isConfigured) {
      _showMessage('Subscriptions are unavailable right now.');
      return;
    }

    setState(() => _isRestoring = true);
    try {
      final result = await _subscriptions.restorePurchases();
      if (!mounted) return;

      switch (result) {
        case SubscriptionPurchaseSuccess():
          await _showPremiumUnlockedAndPop();
        case SubscriptionPurchaseCancelled():
          break;
        case SubscriptionPurchaseFailed(:final message):
          _showMessage(message);
      }
    } finally {
      if (mounted) setState(() => _isRestoring = false);
    }
  }

  Future<void> _showPremiumUnlockedAndPop() async {
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1A1028),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _pink.withValues(alpha: 0.45)),
        ),
        content: Row(
          children: [
            Container(
              height: 36,
              width: 36,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [_pink, _purple]),
              ),
              child: const Icon(
                Icons.workspace_premium_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Welcome to meU+ Premium!',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 2),
      ),
    );

    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (mounted) Navigator.pop(context, true);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1A1028),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        ),
        content: Text(
          message,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.92),
            fontSize: 13.5,
          ),
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _generateParticles() {
    final rng = math.Random(42);
    _particles = List.generate(
      28,
      (_) => _Particle(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        radius: 1.0 + rng.nextDouble() * 2.0,
        speed: 0.06 + rng.nextDouble() * 0.14,
        phase: rng.nextDouble(),
        opacity: 0.18 + rng.nextDouble() * 0.42,
        isPink: rng.nextBool(),
      ),
    );
  }

  Animation<double> _fade(double start, double end) => Tween<double>(
        begin: 0.0,
        end: 1.0,
      ).animate(CurvedAnimation(
        parent: _masterCtrl,
        curve: Interval(start, end, curve: Curves.easeOut),
      ));

  Animation<Offset> _slide(double start, double end,
          {required Offset begin}) =>
      Tween<Offset>(begin: begin, end: Offset.zero).animate(CurvedAnimation(
        parent: _masterCtrl,
        curve: Interval(start, end, curve: Curves.easeOutCubic),
      ));

  @override
  void dispose() {
    _masterCtrl.dispose();
    _particleCtrl.dispose();
    _shimmerCtrl.dispose();
    _glowCtrl.dispose();
    super.dispose();
  }

  // ── Build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _bg,
        body: Stack(
          children: [
            // ── Ambient background glows ─────────────────────────────────
            _AmbientGlows(glowCtrl: _glowCtrl),

            // ── Floating sparkle particles ───────────────────────────────
            AnimatedBuilder(
              animation: _particleCtrl,
              builder: (_, __) => CustomPaint(
                painter: _ParticlePainter(
                  particles: _particles,
                  progress: _particleCtrl.value,
                ),
                child: const SizedBox.expand(),
              ),
            ),

            // ── Scrollable premium content ───────────────────────────────
            SafeArea(
              bottom: false,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                padding: EdgeInsets.fromLTRB(
                  20,
                  0,
                  20,
                  _stickyBottomReserve +
                      MediaQuery.paddingOf(context).bottom,
                ),
                child: Column(
                  children: [
                    _buildTopBar(),
                    const SizedBox(height: 2),
                    _buildBadge(),
                    const SizedBox(height: 16),
                    _buildLogo(),
                    const SizedBox(height: 4),
                    _buildTitle(),
                    const SizedBox(height: 10),
                    _buildSubtitle(),
                    const SizedBox(height: 16),
                    _buildPlanCard(),
                    const SizedBox(height: 16),
                    _buildFeaturesLabel(),
                    const SizedBox(height: 10),
                    _buildFeaturesList(),
                    const SizedBox(height: 10),
                    _buildSecurityCard(),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),

            // ── Pinned bottom CTA (glass) ────────────────────────────────
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _buildStickyBottomBar(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStickyBottomBar(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                _bg.withValues(alpha: 0.0),
                _bg.withValues(alpha: 0.72),
                _bg.withValues(alpha: 0.94),
              ],
              stops: const [0.0, 0.42, 1.0],
            ),
            border: Border(
              top: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
            ),
          ),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildCTA(context),
                  const SizedBox(height: 6),
                  _buildRestoreButton(),
                  const SizedBox(height: 10),
                  _buildFooter(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Top bar ──────────────────────────────────────────────────────────────
  Widget _buildTopBar() {
    return Row(
      children: [
        GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.07),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
            child: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Colors.white,
              size: 18,
            ),
          ),
        ),
      ],
    );
  }

  // ── Premium badge ────────────────────────────────────────────────────────
  Widget _buildBadge() {
    return FadeTransition(
      opacity: _badgeFade,
      child: SlideTransition(
        position: _badgeSlide,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(100),
            gradient: LinearGradient(colors: [
              _pink.withValues(alpha: 0.14),
              _purple.withValues(alpha: 0.14),
            ]),
            border: Border.all(color: _pink.withValues(alpha: 0.38)),
          ),
          child: const Text(
            '✨  PREMIUM ACCESS',
            style: TextStyle(
              color: Color(0xFFFF6FB5),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
        ),
      ),
    );
  }

  // ── Logo ─────────────────────────────────────────────────────────────────
  Widget _buildLogo() {
    return FadeTransition(
      opacity: _logoFade,
      child: ScaleTransition(
        scale: _logoScale,
        child: ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [_pink, _purple],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ).createShader(bounds),
          child: const Text(
            'meU+',
            style: TextStyle(
              color: Colors.white,
              fontSize: 86,
              fontWeight: FontWeight.w900,
              letterSpacing: -5,
              height: 0.92,
            ),
          ),
        ),
      ),
    );
  }

  // ── Title ────────────────────────────────────────────────────────────────
  Widget _buildTitle() {
    return FadeTransition(
      opacity: _titleFade,
      child: SlideTransition(
        position: _titleSlide,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _sparkleIcon(),
            const SizedBox(width: 8),
            const Text(
              'Unlock the best of meU.',
              style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                height: 1.05,
              ),
            ),
            const SizedBox(width: 8),
            _sparkleIcon(),
          ],
        ),
      ),
    );
  }

  Widget _sparkleIcon() => const Text(
        '✦',
        style: TextStyle(color: Color(0xFFB26DFF), fontSize: 16),
      );

  // ── Subtitle ─────────────────────────────────────────────────────────────
  Widget _buildSubtitle() {
    return FadeTransition(
      opacity: _subtitleFade,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.68),
              fontSize: 15,
              height: 1.55,
            ),
            children: const [
              TextSpan(
                  text:
                      'Unlock exclusive soulmate features, priority visibility, and '),
              TextSpan(
                text: '10 Sparks',
                style: TextStyle(
                  color: _pink,
                  fontWeight: FontWeight.w700,
                ),
              ),
              TextSpan(text: ' every month.'),
            ],
          ),
        ),
      ),
    );
  }

  // ── Plan card ────────────────────────────────────────────────────────────
  Widget _buildPlanCard() {
    return FadeTransition(
      opacity: _cardFade,
      child: SlideTransition(
        position: _cardSlide,
        child: _GlassCard(
          borderColor: _pink.withValues(alpha: 0.45),
          glowColor: _pink.withValues(alpha: 0.14),
          child: Row(
            children: [
              // Icon
              Container(
                height: 60,
                width: 60,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_pink, _purple],
                  ),
                ),
                child: const Icon(
                  Icons.workspace_premium_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'meU+ Premium',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: const [
                        _MiniChip(icon: '⚡', label: '10 Sparks'),
                        _MiniChip(icon: '💎', label: 'Priority'),
                        _MiniChip(icon: '🔒', label: 'Exclusive'),
                      ],
                    ),
                  ],
                ),
              ),
              // Price
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (_isLoadingOfferings)
                      SizedBox(
                        height: 30,
                        width: 30,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white.withValues(alpha: 0.55),
                        ),
                      )
                    else
                      ShaderMask(
                        shaderCallback: (b) => const LinearGradient(
                          colors: [Colors.white, Color(0xFFFFD6EE)],
                        ).createShader(b),
                        child: Text(
                          _monthlyPrice,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            height: 1,
                            letterSpacing: -1,
                          ),
                        ),
                      ),
                    Text(
                      '/ month',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 11,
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

  // ── Features label ───────────────────────────────────────────────────────
  Widget _buildFeaturesLabel() {
    return Align(
      alignment: Alignment.centerLeft,
      child: FadeTransition(
        opacity: _featureFades.first,
        child: const Text(
          '✨  PREMIUM FEATURES',
          style: TextStyle(
            color: Color(0xFFFF69B4),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
          ),
        ),
      ),
    );
  }

  // ── Features list ────────────────────────────────────────────────────────
  Widget _buildFeaturesList() {
    return ListView.separated(
      shrinkWrap: true,
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: _features.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        return FadeTransition(
          opacity: _featureFades[i],
          child: SlideTransition(
            position: _featureSlides[i],
            child: _FeatureTile(feature: _features[i]),
          ),
        );
      },
    );
  }

  // ── Security card ────────────────────────────────────────────────────────
  Widget _buildSecurityCard() {
    return FadeTransition(
      opacity: _securityFade,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.white.withValues(alpha: 0.04),
          border:
              Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: Row(
          children: [
            Icon(
              Icons.verified_user_outlined,
              color: Colors.white.withValues(alpha: 0.65),
              size: 26,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Safe & Secure Payments',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Cancel anytime. No hidden charges.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.52),
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.lock_rounded, color: _purple, size: 22),
          ],
        ),
      ),
    );
  }

  // ── CTA button ───────────────────────────────────────────────────────────
  Widget _buildCTA(BuildContext context) {
    return FadeTransition(
      opacity: _ctaFade,
      child: ScaleTransition(
        scale: _ctaScale,
        child: AnimatedBuilder(
          animation: _shimmerCtrl,
          builder: (_, child) => _ShimmerButton(
            shimmerProgress: _shimmerCtrl.value,
            enabled: !_isBusy,
            onTap: _onUpgradeTap,
            child: child!,
          ),
          child: _isPurchasing
              ? const Center(
                  child: SizedBox(
                    height: 24,
                    width: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  ),
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Align(
                      alignment: Alignment.center,
                      child: _ctaIconBox(Icons.workspace_premium_rounded),
                    ),
                    const Spacer(),
                    const Center(
                      child: Text(
                        'Upgrade to meU+',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          height: 1,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Align(
                      alignment: Alignment.center,
                      child: _ctaIconBox(Icons.arrow_forward_rounded),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildRestoreButton() {
    return FadeTransition(
      opacity: _ctaFade,
      child: TextButton(
        onPressed: _isBusy ? null : _onRestoreTap,
        style: TextButton.styleFrom(
          foregroundColor: Colors.white.withValues(alpha: 0.55),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: _isRestoring
            ? SizedBox(
                height: 16,
                width: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white.withValues(alpha: 0.55),
                ),
              )
            : const Text(
                'Restore purchases',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.1,
                ),
              ),
      ),
    );
  }

  Widget _ctaIconBox(IconData icon) => Container(
        alignment: Alignment.center,
        height: 40,
        width: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.14),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      );

  // ── Footer ───────────────────────────────────────────────────────────────
  Widget _buildFooter() {
    return FadeTransition(
      opacity: _ctaFade,
      child: RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.52),
            fontSize: 12.5,
            height: 1.45,
          ),
          children: const [
            TextSpan(text: 'Most meaningful connections on meU start with '),
            TextSpan(
              text: 'Sparks',
              style: TextStyle(
                color: _pink,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextSpan(text: ' ✨'),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
//  Shimmer CTA Button
// ============================================================================
class _ShimmerButton extends StatelessWidget {
  final double shimmerProgress;
  final VoidCallback onTap;
  final Widget child;
  final bool enabled;

  const _ShimmerButton({
    required this.shimmerProgress,
    required this.onTap,
    required this.child,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.72,
        child: Container(
        width: double.infinity,
        height: 60,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(100),
          gradient: const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFFFF3FA4), Color(0xFFB26DFF)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF3FA4).withValues(alpha: 0.45),
              blurRadius: 28,
              offset: const Offset(0, 10),
            ),
            BoxShadow(
              color: const Color(0xFFB26DFF).withValues(alpha: 0.22),
              blurRadius: 40,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(100),
          child: Stack(
            children: [
              // Shimmer sweep overlay
              Positioned.fill(
                child: CustomPaint(
                  painter: _ShimmerPainter(progress: shimmerProgress),
                ),
              ),
              // Button content
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: child,
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _ShimmerPainter extends CustomPainter {
  final double progress;
  _ShimmerPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width * (progress * 1.6 - 0.3);
    final paint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.transparent,
          Colors.white.withValues(alpha: 0.22),
          Colors.transparent,
        ],
        stops: const [0, 0.5, 1],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        transform: GradientRotation(math.pi / 6),
      ).createShader(Rect.fromLTWH(x - 60, 0, 120, size.height));
    canvas.drawRect(Rect.fromLTWH(x - 60, 0, 120, size.height), paint);
  }

  @override
  bool shouldRepaint(_ShimmerPainter old) => old.progress != progress;
}

// ============================================================================
//  Ambient background glows
// ============================================================================
class _AmbientGlows extends StatelessWidget {
  final AnimationController glowCtrl;
  const _AmbientGlows({required this.glowCtrl});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: glowCtrl,
      builder: (_, __) {
        final t = glowCtrl.value;
        return Stack(
          children: [
            // Top-right pink glow
            Positioned(
              top: -140 + t * 20,
              right: -90,
              child: _radialGlow(
                size: 340,
                color: const Color(0xFFFF3FA4).withValues(alpha: 0.32 + t * 0.08),
              ),
            ),
            // Mid-left purple glow
            Positioned(
              top: 260 - t * 18,
              left: -150,
              child: _radialGlow(
                size: 280,
                color: const Color(0xFFB26DFF).withValues(alpha: 0.16 + t * 0.06),
              ),
            ),
            // Bottom-center glow (dim)
            Positioned(
              bottom: -60,
              left: 0,
              right: 0,
              child: Center(
                child: _radialGlow(
                  size: 320,
                  color: const Color(0xFFFF3FA4).withValues(alpha: 0.10 + t * 0.05),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _radialGlow({required double size, required Color color}) =>
      Container(
        height: size,
        width: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, Colors.transparent]),
        ),
      );
}

// ============================================================================
//  Particle system
// ============================================================================
class _Particle {
  final double x, y, radius, speed, phase, opacity;
  final bool isPink;
  _Particle({
    required this.x,
    required this.y,
    required this.radius,
    required this.speed,
    required this.phase,
    required this.opacity,
    required this.isPink,
  });
}

class _ParticlePainter extends CustomPainter {
  final List<_Particle> particles;
  final double progress;

  _ParticlePainter({required this.particles, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final t = (progress + p.phase) % 1.0;
      final dy = -t * p.speed;
      final yy = ((p.y + dy) % 1.0) * size.height;
      final xx = p.x * size.width +
          math.sin((t + p.phase) * math.pi * 2) * 8;
      final paint = Paint()
        ..color = (p.isPink
                ? const Color(0xFFFF4FA3)
                : const Color(0xFFB26DFF))
            .withValues(alpha: p.opacity * (1 - (t < 0.15 ? t / 0.15 : t > 0.85 ? (1 - t) / 0.15 : 1.0)))
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(xx, yy), p.radius, paint);
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter old) => true;
}

// ============================================================================
//  Glass card container
// ============================================================================
class _GlassCard extends StatelessWidget {
  final Widget child;
  final Color borderColor;
  final Color glowColor;

  const _GlassCard({
    required this.child,
    required this.borderColor,
    required this.glowColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.07),
            Colors.white.withValues(alpha: 0.02),
          ],
        ),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(color: glowColor, blurRadius: 36, spreadRadius: 0),
        ],
      ),
      child: child,
    );
  }
}

// ============================================================================
//  Feature tile with press animation
// ============================================================================
class _Feature {
  final String title, subtitle, emoji;
  const _Feature({
    required this.title,
    required this.subtitle,
    required this.emoji,
  });
}

class _FeatureTile extends StatefulWidget {
  final _Feature feature;
  const _FeatureTile({super.key, required this.feature});

  @override
  State<_FeatureTile> createState() => _FeatureTileState();
}

class _FeatureTileState extends State<_FeatureTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressCtrl;
  late final Animation<double> _pressScale;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      reverseDuration: const Duration(milliseconds: 200),
    );
    _pressScale = Tween<double>(begin: 1.0, end: 0.97).animate(
      CurvedAnimation(parent: _pressCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _pressCtrl.forward(),
      onTapUp: (_) => _pressCtrl.reverse(),
      onTapCancel: () => _pressCtrl.reverse(),
      child: ScaleTransition(
        scale: _pressScale,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.07),
                Colors.white.withValues(alpha: 0.03),
              ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            children: [
              // Icon box
              Container(
                height: 58,
                width: 58,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(17),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFFF4FA3), Color(0xFFB26DFF)],
                  ),
                ),
                child: Center(
                  child: Text(
                    widget.feature.emoji,
                    style: const TextStyle(fontSize: 24),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              // Texts
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.feature.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.feature.subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.62),
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // Check badge
              Container(
                height: 32,
                width: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFFF4FA3),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF4FA3).withValues(alpha: 0.35),
                      blurRadius: 14,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 17,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
//  Mini chip (inside plan card)
// ============================================================================
class _MiniChip extends StatelessWidget {
  final String icon, label;
  const _MiniChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(icon, style: const TextStyle(fontSize: 11)),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.80),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}