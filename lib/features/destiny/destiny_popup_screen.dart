import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:flutter/physics.dart';
import 'dart:ui';
import '../../core/constants/app_routes.dart';
import '../../core/enums/compatibility_tier.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/theme_extensions.dart';
import 'destiny_queue_service.dart';

/// Destiny Popup Screen — Final Polish (1% pass)
///
/// CHANGES IN THIS VERSION:
///
/// [ICON]
///   - Replaced emoji String with IconData — no more system emoji rendering
///   - _getIcon() now returns IconData (Icons.favorite_rounded / Icons.auto_awesome_rounded)
///   - Icon color: warm muted gold Color(0xFFBF8A4E) — antique gold, not yellow
///   - Icon size: 30 — balanced within the 76px frosted container
///
/// [ICON CONTAINER BORDER]
///   - Border opacity: 0.55 → 0.28 — dissolves into background, glass-like
///   - Border width: 1.0 → 0.8 — hairline, barely structural
///
/// [BUTTON GRADIENT]
///   - Color(0xFFEA1E8C) → Color(0xFFD4197F) — ~8% toward dusty rose, less neon
///   - Color(0xFFCA1A7C) → Color(0xFFB81570) — deeper anchor, rich not loud
///
/// Everything else — layout, animations, spacing, logic, Firebase — unchanged.

class DestinyPopupScreen extends StatefulWidget {
  const DestinyPopupScreen({
    super.key,
    required this.tier,
    required this.profileId,
  });

  final CompatibilityTier tier;
  final String profileId;

  @override
  State<DestinyPopupScreen> createState() => _DestinyPopupScreenState();
}

class _DestinyPopupScreenState extends State<DestinyPopupScreen>
    with TickerProviderStateMixin {

  // ── Entry (staggered) ──────────────────────────────────────────────────────
  late AnimationController _entryController;

  late Animation<double>  _iconFade;
  late Animation<double>  _iconScale;
  late Animation<double>  _titleFade;
  late Animation<Offset>  _titleSlide;
  late Animation<double>  _subtitleFade;
  late Animation<Offset>  _subtitleSlide;
  late Animation<double>  _ctaFade;
  late Animation<Offset>  _ctaSlide;
  late Animation<double>  _spotlightFade;

  // ── Ambient drift ──────────────────────────────────────────────────────────
  late AnimationController _ambientController;
  late Animation<double>   _orbOneX, _orbOneY;
  late Animation<double>   _orbTwoX, _orbTwoY;

  // ── Icon pulse ─────────────────────────────────────────────────────────────
  late AnimationController _pulseController;
  late Animation<double>   _pulseScale;
  late Animation<double>   _pulseOpacity;

  @override
  void initState() {
    super.initState();
    _setupEntryAnimations();
    _setupAmbientAnimations();
    _setupPulseAnimation();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _entryController.forward(from: 0.01);
      }
    });
  }

  // ── Setup ──────────────────────────────────────────────────────────────────

  void _setupEntryAnimations() {
    _entryController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _iconFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: const Interval(0.0, 0.32, curve: Curves.easeOut),
      ),
    );
    _iconScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: const Interval(0.0, 0.38, curve: Curves.easeOutCubic),
      ),
    );

    _spotlightFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
      ),
    );

    _titleFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: const Interval(0.22, 0.54, curve: Curves.easeOut),
      ),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: const Interval(0.22, 0.54, curve: Curves.easeOutCubic),
      ),
    );

    _subtitleFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: const Interval(0.40, 0.68, curve: Curves.easeOut),
      ),
    );
    _subtitleSlide = Tween<Offset>(
      begin: const Offset(0, 0.10),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: const Interval(0.40, 0.68, curve: Curves.easeOutCubic),
      ),
    );

    _ctaFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: const Interval(0.60, 1.0, curve: Curves.easeOut),
      ),
    );
    _ctaSlide = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: const Interval(0.60, 1.0, curve: Curves.easeOutCubic),
      ),
    );
  }

  void _setupAmbientAnimations() {
    _ambientController = AnimationController(
      duration: const Duration(seconds: 16),
      vsync: this,
    )..repeat(reverse: true);

    _orbOneX = Tween<double>(begin: -0.05, end: 0.05).animate(
      CurvedAnimation(parent: _ambientController, curve: Curves.easeInOut),
    );
    _orbOneY = Tween<double>(begin: -0.04, end: 0.06).animate(
      CurvedAnimation(parent: _ambientController, curve: Curves.easeInOut),
    );
    _orbTwoX = Tween<double>(begin: 0.04, end: -0.04).animate(
      CurvedAnimation(
        parent: _ambientController,
        curve: const Interval(0.1, 1.0, curve: Curves.easeInOut),
      ),
    );
    _orbTwoY = Tween<double>(begin: 0.03, end: -0.05).animate(
      CurvedAnimation(
        parent: _ambientController,
        curve: const Interval(0.1, 1.0, curve: Curves.easeInOut),
      ),
    );
  }

  void _setupPulseAnimation() {
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2800),
      vsync: this,
    )..repeat(reverse: true);

    _pulseScale = Tween<double>(begin: 0.94, end: 1.10).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _pulseOpacity = Tween<double>(begin: 0.14, end: 0.32).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _entryController.dispose();
    _ambientController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  // ── Tier content ───────────────────────────────────────────────────────────

  /// CHANGED: String → IconData. No more emoji rendering.
  IconData _getIcon() {
    switch (widget.tier) {
      case CompatibilityTier.soulmate:
        return Icons.favorite_rounded;       // soft heart — designed glyph
      case CompatibilityTier.madeForYou:
        return Icons.auto_awesome_rounded;   // sparkle cluster — replaces 💫
      case CompatibilityTier.strongSpark:
        return Icons.auto_awesome_rounded;   // same — both spark tiers
      default:
        return Icons.auto_awesome_rounded;
    }
  }

  String _getTitle() {
    switch (widget.tier) {
      case CompatibilityTier.soulmate:
        return 'A rare soulmate detected';
      case CompatibilityTier.madeForYou:
        return 'Someone made for you appeared';
      case CompatibilityTier.strongSpark:
        return 'A strong spark nearby';
      default:
        return 'A special connection';
    }
  }

  String _getSubtitle() {
    switch (widget.tier) {
      case CompatibilityTier.soulmate:
        return 'Some paths cross once. This feels like one of those.';
      case CompatibilityTier.madeForYou:
        return 'Quiet coincidences brought you both here today.';
      case CompatibilityTier.strongSpark:
        return 'Something pulled them closer. You felt it too.';
      default:
        return 'A moment like this doesn\'t come often. Stay.';
    }
  }

  // ── Navigation + Firebase (unchanged) ─────────────────────────────────────

  void _handleReveal() async {
    final destinyQueueService = DestinyQueueService();
    await destinyQueueService.markPlayed(widget.profileId);
    if (mounted) {
      AppNavigator.pop(context);
      AppNavigator.pushNamed(
        context,
        AppRoutes.soulmateGuessGame,
        arguments: widget.profileId,
      );
    }
  }

  void _handleClose() async {
    final destinyQueueService = DestinyQueueService();
    await destinyQueueService.markMissed(widget.profileId, widget.tier);
    if (mounted) AppNavigator.pop(context);
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return WillPopScope(
      onWillPop: () async {
        _handleClose();
        return true;
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            _buildBackground(),
            _buildAmbientOrbs(size),
            _buildCenterSpotlight(size),
            SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Spacer(flex: 2),
                  _buildPulsingIcon(),
                  const SizedBox(height: 44),
                  _buildTitle(),
                  const SizedBox(height: 18),
                  _buildSubtitle(),
                  const Spacer(flex: 5),
                  _buildCtaArea(),
                  const SizedBox(height: 52),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Background ─────────────────────────────────────────────────────────────

  Widget _buildBackground() {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color background = context.colors.background;
    return Positioned.fill(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          decoration: BoxDecoration(
            gradient: isDark
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      background,
                      Color.lerp(background, Colors.black, 0.12) ?? background,
                      Color.lerp(background, Colors.black, 0.18) ?? background,
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  )
                : const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFFFF5F7),
                      Color(0xFFFCECF4),
                      Color(0xFFF0E6FA),
                      Color(0xFFFCECF0),
                    ],
                    stops: [0.0, 0.35, 0.70, 1.0],
                  ),
          ),
        ),
      ),
    );
  }

  // ── Center radial spotlight ────────────────────────────────────────────────

  Widget _buildCenterSpotlight(Size size) {
    return Positioned(
      top: size.height * 0.10,
      left: size.width * 0.5 - size.width * 0.72,
      child: AnimatedBuilder(
        animation: _entryController,
        builder: (context, child) {
          final controllerValue = _entryController.value;
          return Opacity(
            opacity: controllerValue < 0.05 ? 1.0 : _spotlightFade.value,
            child: child,
          );
        },
        child: IgnorePointer(
          child: Container(
            width: size.width * 1.44,
            height: size.height * 0.60,
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: 0.58,
                colors: [
                  Colors.white.withOpacity(0.072),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Ambient drifting orbs ──────────────────────────────────────────────────

  Widget _buildAmbientOrbs(Size size) {
    return AnimatedBuilder(
      animation: _ambientController,
      builder: (context, _) {
        return Stack(
          children: [
            Positioned(
              top: size.height * (0.02 + _orbOneY.value),
              right: size.width * (-0.15 + _orbOneX.value),
              child: _GlowOrb(
                size: size.width * 0.85,
                color: const Color(0xFFE91E8C),
                opacity: 0.09,
              ),
            ),
            Positioned(
              top: size.height * (0.28 + _orbTwoY.value * 0.5),
              left: size.width * (0.1 + _orbTwoX.value * 0.5),
              child: _GlowOrb(
                size: size.width * 0.70,
                color: const Color(0xFFCE93D8),
                opacity: 0.07,
              ),
            ),
            Positioned(
              bottom: size.height * (0.02 - _orbTwoY.value * 0.3),
              left: size.width * (-0.20 + _orbTwoX.value),
              child: _GlowOrb(
                size: size.width * 0.90,
                color: const Color(0xFFB39DDB),
                opacity: 0.08,
              ),
            ),
          ],
        );
      },
    );
  }

  // ── Icon with frosted glass aura ───────────────────────────────────────────

  Widget _buildPulsingIcon() {
    return AnimatedBuilder(
      animation: _entryController,
      builder: (context, child) {
        final controllerValue = _entryController.value;
        return Opacity(
          opacity: controllerValue < 0.05 ? 1.0 : _iconFade.value,
          child: child,
        );
      },
      child: ScaleTransition(
        scale: _iconScale,
        child: AnimatedBuilder(
          animation: _pulseController,
          builder: (context, _) {
            return SizedBox(
              width: 112,
              height: 112,
              child: Stack(
                alignment: Alignment.center,
                children: [

                  // Outer ambient bloom ring
                  Transform.scale(
                    scale: _pulseScale.value,
                    child: Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            AppThemeKit.rosePink.withOpacity(
                              _pulseOpacity.value,
                            ),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Frosted glass container
                  ClipOval(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              Colors.white.withOpacity(0.72),
                              Colors.white.withOpacity(0.42),
                            ],
                          ),
                          // CHANGED: 0.55 → 0.28, width 1.0 → 0.8
                          border: Border.all(
                            color: Colors.white.withOpacity(0.28),
                            width: 0.8,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppThemeKit.rosePink.withOpacity(0.12),
                              blurRadius: 18,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        // CHANGED: Text(emoji) → Icon(IconData)
                        child: Icon(
                          _getIcon(),
                          size: 30,
                          color: const Color(0xFFBF8A4E), // warm muted gold
                        ),
                      ),
                    ),
                  ),

                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // ── Title ──────────────────────────────────────────────────────────────────

  Widget _buildTitle() {
    return AnimatedBuilder(
      animation: _entryController,
      builder: (context, child) {
        final controllerValue = _entryController.value;
        return Opacity(
          opacity: controllerValue < 0.05 ? 1.0 : _titleFade.value,
          child: child,
        );
      },
      child: SlideTransition(
        position: _titleSlide,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 48),
          child: Text(
            _getTitle(),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 33,
              fontWeight: FontWeight.w300,
              height: 1.32,
              letterSpacing: -0.2,
              color: context.colors.textPrimary,
              fontFamily: AppThemeKit.headlineMedium(context).fontFamily,
            ),
          ),
        ),
      ),
    );
  }

  // ── Subtitle ───────────────────────────────────────────────────────────────

  Widget _buildSubtitle() {
    return AnimatedBuilder(
      animation: _entryController,
      builder: (context, child) {
        final controllerValue = _entryController.value;
        return Opacity(
          opacity: controllerValue < 0.05 ? 1.0 : _subtitleFade.value,
          child: child,
        );
      },
      child: SlideTransition(
        position: _subtitleSlide,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 56),
          child: Text(
            _getSubtitle(),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w400,
              height: 1.72,
              letterSpacing: 0.15,
              color: context.colors.textSecondary.withOpacity(0.75),
              fontFamily: AppThemeKit.bodyMedium(context).fontFamily,
            ),
          ),
        ),
      ),
    );
  }

  // ── CTA area ───────────────────────────────────────────────────────────────

  Widget _buildCtaArea() {
    return AnimatedBuilder(
      animation: _entryController,
      builder: (context, child) {
        final controllerValue = _entryController.value;
        return Opacity(
          opacity: controllerValue < 0.05 ? 1.0 : _ctaFade.value,
          child: child,
        );
      },
      child: SlideTransition(
        position: _ctaSlide,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              _RevealButton(onPressed: _handleReveal),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: _handleClose,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 24,
                  ),
                  child: Text(
                    'Maybe later',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w400,
                      letterSpacing: 0.25,
                      color: AppThemeKit.textSecondary.withOpacity(0.45),
                      fontFamily: AppThemeKit.bodyMedium(context).fontFamily,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _RevealButton — spring-physics press feedback
// ─────────────────────────────────────────────────────────────────────────────

class _RevealButton extends StatefulWidget {
  const _RevealButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  State<_RevealButton> createState() => _RevealButtonState();
}

class _RevealButtonState extends State<_RevealButton>
    with SingleTickerProviderStateMixin {

  late AnimationController _pressController;
  late Animation<double> _scaleAnim;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
      lowerBound: 0.0,
      upperBound: 1.0,
      value: 0.0,
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.962).animate(
      CurvedAnimation(parent: _pressController, curve: Curves.easeIn),
    );
  }

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails _) {
    _isPressed = true;
    _pressController.animateTo(
      1.0,
      duration: const Duration(milliseconds: 80),
      curve: Curves.easeIn,
    );
  }

  void _onTapUp(TapUpDetails _) {
    _release();
    widget.onPressed();
  }

  void _onTapCancel() => _release();

  void _release() {
    if (!_isPressed) return;
    _isPressed = false;
    final spring = SpringDescription.withDampingRatio(
      mass: 1.0,
      stiffness: 320.0,
      ratio: 0.72,
    );
    final sim = SpringSimulation(spring, _pressController.value, 0.0, -8.0);
    _pressController.animateWith(sim);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      child: AnimatedBuilder(
        animation: _scaleAnim,
        builder: (context, _) {
          final gf = _scaleAnim.value;
          return Transform.scale(
            scale: _scaleAnim.value,
            child: Container(
              width: double.infinity,
              height: 58,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                // CHANGED: both stops desaturated ~8% toward dusty rose
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFD4197F), // was 0xFFEA1E8C
                    Color(0xFFB81570), // was 0xFFCA1A7C
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFD4197F).withOpacity(0.28 * gf),
                    blurRadius: 22,
                    spreadRadius: 0,
                    offset: const Offset(0, 7),
                  ),
                  BoxShadow(
                    color: const Color(0xFFD4197F).withOpacity(0.13 * gf),
                    blurRadius: 44,
                    spreadRadius: 0,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const Text(
                'Reveal',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.55,
                  color: Colors.white,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _GlowOrb
// ─────────────────────────────────────────────────────────────────────────────

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({
    required this.size,
    required this.color,
    required this.opacity,
  });

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withOpacity(opacity),
            Colors.transparent,
          ],
          stops: const [0.0, 1.0],
        ),
      ),
    );
  }
}