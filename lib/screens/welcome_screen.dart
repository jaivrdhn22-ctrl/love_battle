import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:flutter/services.dart';
import '../core/constants/app_routes.dart';

/// Welcome / Front Page — GLOBAL PREMIUM EDITION
/// Design language: Cinematic dark luxury, editorial scale, atmospheric depth
/// Logo: Dramatically oversized hero element with radial glow halo
/// Typography: Oversized brand wordmark, generous breathing room
/// Motion: Cinematic staggered reveal, floating particles, pulsing CTA glow
///
/// Modes:
/// 1. Interactive (default) - Shows button for new users
/// 2. Auto-pass (returning users) - Auto-navigates after 2 seconds
class WelcomeScreen extends StatefulWidget {
  final bool autoPass;

  const WelcomeScreen({
    super.key,
    this.autoPass = false,
  });

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with TickerProviderStateMixin {
  bool _animationInitialized = false;
  bool _hasNavigated = false;

  // ── Entrance sequence ──────────────────────────────────────────────────────
  late AnimationController _entranceCtrl;
  late Animation<double> _logoFade;
  late Animation<double> _logoScale;
  late Animation<double> _glowPulseEntrance;
  late Animation<double> _wordmarkFade;
  late Animation<double> _wordmarkSlide;
  late Animation<double> _taglineFade;
  late Animation<double> _taglineSlide;
  late Animation<double> _dividerWidth;
  late Animation<double> _buttonFade;
  late Animation<double> _buttonSlide;

  // ── Continuous ambient loops ───────────────────────────────────────────────
  late AnimationController _glowCtrl;   // logo halo pulse
  late Animation<double> _glowPulse;

  late AnimationController _buttonGlowCtrl;  // CTA glow breathe
  late Animation<double> _buttonGlow;

  late AnimationController _particleCtrl;   // floating particles
  late Animation<double> _particleAnim;

  late AnimationController _bgCtrl;  // background warmth drift
  late Animation<double> _bgAnim;

  // ── Particle system ────────────────────────────────────────────────────────
  final List<_Particle> _particles = [];
  final _random = math.Random(42);

  @override
  void initState() {
    super.initState();
    assert(() {
      debugPrint('WELCOME SCREEN INIT');
      return true;
    }());

    if (!_animationInitialized) {
      _animationInitialized = true;

      _buildParticles();
      _setupAnimations();

      // IMPORTANT: delay animation start to next frame
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        _entranceCtrl.value = 0.0;
        _startAnimations();
      });
    }

    if (widget.autoPass) {
      Future.delayed(const Duration(seconds: 2), () {
        if (!_hasNavigated && mounted) {
          _hasNavigated = true;
          AppNavigator.pushReplacementNamed(context, AppRoutes.home);
        }
      });
    }
  }

  void _buildParticles() {
    for (int i = 0; i < 10; i++) {
      _particles.add(_Particle(
        x: _random.nextDouble(),
        y: _random.nextDouble(),
        radius: 1.2 + _random.nextDouble() * 2.4,
        speed: 0.008 + _random.nextDouble() * 0.018,
        phase: _random.nextDouble() * math.pi * 2,
        opacity: 0.10 + _random.nextDouble() * 0.25,
      ));
    }
  }

  void _setupAnimations() {
    // ── Entrance: 2800ms total cinematic sequence ──────────────────────────
    _entranceCtrl = AnimationController(
      duration: const Duration(milliseconds: 2800),
      vsync: this,
    );

    // Logo: scale from 0.88→1.0, fade 0→1, first 700ms
    _logoFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.0, 0.28, curve: Curves.easeOut),
      ),
    );
    _logoScale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.0, 0.28, curve: Curves.easeOutCubic),
      ),
    );
    _glowPulseEntrance = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.14, 0.50, curve: Curves.easeOut),
      ),
    );

    // Wordmark: slides up 20px, fades in, after 600ms
    _wordmarkFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.28, 0.55, curve: Curves.easeOut),
      ),
    );
    _wordmarkSlide = Tween<double>(begin: 22.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.28, 0.55, curve: Curves.easeOutCubic),
      ),
    );

    // Divider line: expands outward, after wordmark
    _dividerWidth = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.42, 0.62, curve: Curves.easeOut),
      ),
    );

    // Tagline: after divider
    _taglineFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.52, 0.74, curve: Curves.easeOut),
      ),
    );
    _taglineSlide = Tween<double>(begin: 14.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.52, 0.74, curve: Curves.easeOutCubic),
      ),
    );

    // Button: last, slides up 16px
    _buttonFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.70, 1.0, curve: Curves.easeOut),
      ),
    );
    _buttonSlide = Tween<double>(begin: 20.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.70, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    // ── Continuous: logo glow halo breathes, 3.2s cycle ─────────────────
    _glowCtrl = AnimationController(
      duration: const Duration(milliseconds: 3200),
      vsync: this,
    );
    _glowPulse = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _glowCtrl, curve: Curves.easeInOut),
    );

    // ── Continuous: CTA button glow breathes, 2.2s cycle ────────────────
    _buttonGlowCtrl = AnimationController(
      duration: const Duration(milliseconds: 2200),
      vsync: this,
    );
    _buttonGlow = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _buttonGlowCtrl, curve: Curves.easeInOut),
    );

    // ── Continuous: particles float upward, 8s cycle ─────────────────────
    _particleCtrl = AnimationController(
      duration: const Duration(seconds: 8),
      vsync: this,
    );
    _particleAnim = Tween<double>(begin: 0.0, end: 1.0).animate(_particleCtrl);

    // ── Continuous: bg warmth drift, 28s ─────────────────────────────────
    _bgCtrl = AnimationController(
      duration: const Duration(seconds: 28),
      vsync: this,
    );
    _bgAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _bgCtrl, curve: Curves.easeInOut),
    );
  }

  void _startAnimations() {
    _entranceCtrl.forward().whenComplete(() {
      if (!mounted) return;

      _glowCtrl.repeat(reverse: true);
      _buttonGlowCtrl.repeat(reverse: true);
      _particleCtrl.repeat();
      _bgCtrl.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _entranceCtrl.dispose();
    _glowCtrl.dispose();
    _buttonGlowCtrl.dispose();
    _particleCtrl.dispose();
    _bgCtrl.dispose();
    super.dispose();
  }

  void _navigateToVerification() {
    if (!_hasNavigated && mounted) {
      _hasNavigated = true;
      AppNavigator.pushReplacementNamed(context, AppRoutes.verification);
    }
  }

  // ── Gradient constants ─────────────────────────────────────────────────────
  static const _pink = Color(0xFFFF4D8D);
  static const _purple = Color(0xFFB14EFF);
  static const _deepPurple = Color(0xFF6A1FD0);
  static const _wordmarkGradient = LinearGradient(
    colors: [_pink, _purple],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
  static const _ctaGradient = LinearGradient(
    colors: [_pink, _purple],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            // ── 1. Background: deep dark with subtle warm drift ──────────
            AnimatedBuilder(
              animation: _bgAnim,
              builder: (context, _) => RepaintBoundary(
                child: _buildBackground(size),
              ),
            ),

            // ── 2. Floating particles ────────────────────────────────────
            AnimatedBuilder(
              animation: _particleAnim,
              builder: (context, _) => RepaintBoundary(
                child: _buildParticleLayer(size),
              ),
            ),

            // ── 3. Radial glow behind logo ───────────────────────────────
            AnimatedBuilder(
              animation: Listenable.merge([_glowPulse, _glowPulseEntrance]),
              builder: (context, _) => _buildLogoGlowHalo(size),
            ),

            // ── 4. Main content ──────────────────────────────────────────
            SafeArea(
              child: RepaintBoundary(
                child: _buildContent(size),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Background ─────────────────────────────────────────────────────────────
  Widget _buildBackground(Size size) {
    final warmShift = _bgAnim.value;
    return Container(
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0.0, -0.30),
          radius: 1.6,
          colors: [
            Color.lerp(
              const Color(0xFF1A0A22),
              const Color(0xFF220A1A),
              warmShift * 0.35,
            )!,
            const Color(0xFF0D0810),
            const Color(0xFF070508),
          ],
          stops: const [0.0, 0.55, 1.0],
        ),
      ),
    );
  }

  // ── Particles ──────────────────────────────────────────────────────────────
  Widget _buildParticleLayer(Size size) {
    return CustomPaint(
      size: size,
      painter: _ParticlePainter(
        particles: _particles,
        progress: _particleAnim.value,
        pink: _pink,
        purple: _purple,
      ),
    );
  }

  // ── Radial glow halo behind logo ───────────────────────────────────────────
  Widget _buildLogoGlowHalo(Size size) {
    // Entrance fade × continuous pulse
    final entranceAlpha = _glowPulseEntrance.value;
    final pulseAlpha = 0.72 + _glowPulse.value * 0.28;
    final combined = entranceAlpha * pulseAlpha;
    final glowRadius = size.width * (0.52 + _glowPulse.value * 0.06);

    return Positioned(
      top: size.height * 0.095,
      left: size.width / 2 - glowRadius,
      child: Container(
        width: glowRadius * 2,
        height: glowRadius * 2,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              _pink.withOpacity(0.165 * combined),
              _purple.withOpacity(0.105 * combined),
              _deepPurple.withOpacity(0.0525 * combined),
              Colors.transparent,
            ],
            stops: const [0.0, 0.40, 0.70, 1.0],
          ),
        ),
      ),
    );
  }

  // ── Main content column ────────────────────────────────────────────────────
  Widget _buildContent(Size size) {
    return Column(
      children: [
        // Logo hero — refined height for stronger visual balance
        SizedBox(
          height: size.height * 0.42,
          child: Center(
            child: FadeTransition(
              opacity: _logoFade,
              child: ScaleTransition(
                scale: _logoScale,
                child: Image.asset(
                  'assets/images/meu_logo.png',
                  cacheWidth: 512,
                  height: size.height * 0.36,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),

        // Brand + tagline block
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              // Brand wordmark — oversized editorial scale
              FadeTransition(
                opacity: _wordmarkFade,
                child: AnimatedBuilder(
                  animation: _wordmarkSlide,
                  builder: (_, child) => Transform.translate(
                    offset: Offset(0, _wordmarkSlide.value),
                    child: child,
                  ),
                  child: ShaderMask(
                    blendMode: BlendMode.srcIn,
                    shaderCallback: (bounds) =>
                        _wordmarkGradient.createShader(bounds),
                    child: Text(
                      'meU',
                      style: TextStyle(
                        fontSize: size.height * 0.075,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 3.5,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 8),

              // Animated divider — expands from centre
              FadeTransition(
                opacity: _dividerWidth,
                child: SizedBox(
                  width: 120,
                  height: 1.2,
                  child: AnimatedBuilder(
                    animation: _dividerWidth,
                    builder: (_, child) => Transform.scale(
                      scaleX: _dividerWidth.value,
                      alignment: Alignment.center,
                      child: child,
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            _pink.withOpacity(0.7),
                            _purple.withOpacity(0.7),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Tagline — refined spaced caps
              FadeTransition(
                opacity: _taglineFade,
                child: AnimatedBuilder(
                  animation: _taglineSlide,
                  builder: (_, child) => Transform.translate(
                    offset: Offset(0, _taglineSlide.value),
                    child: child,
                  ),
                  child: Text(
                    'JUST ME AND YOU',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withOpacity(0.55),
                      letterSpacing: 3.0,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // CTA button
        if (!widget.autoPass)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: FadeTransition(
              opacity: _buttonFade,
              child: AnimatedBuilder(
                animation: Listenable.merge([_buttonSlide, _buttonGlow]),
                builder: (context, _) {
                  final glowIntensity = 0.30 + _buttonGlow.value * 0.20;
                  return Transform.translate(
                    offset: Offset(0, _buttonSlide.value),
                    child: GestureDetector(
                      onTap: _navigateToVerification,
                      child: Container(
                        width: double.infinity,
                        height: 62,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(31),
                          gradient: _ctaGradient,
                          boxShadow: [
                            BoxShadow(
                              color: _pink.withOpacity(glowIntensity),
                              blurRadius: 28,
                              spreadRadius: 0,
                              offset: const Offset(0, 6),
                            ),
                            BoxShadow(
                              color: _purple.withOpacity(glowIntensity * 0.6),
                              blurRadius: 36,
                              spreadRadius: 0,
                              offset: const Offset(0, 12),
                            ),
                            BoxShadow(
                              color: Colors.black.withOpacity(0.35),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              top: 0,
                              left: 24,
                              right: 24,
                              child: Container(
                                height: 1,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.transparent,
                                      Colors.white.withOpacity(0.35),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const Center(
                              child: Text(
                                'Get Started',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

        SizedBox(height: size.height * 0.035),
      ],
    );
  }

}

// ── Particle data model ────────────────────────────────────────────────────────
class _Particle {
  final double x;       // 0..1 normalized x
  final double y;       // 0..1 normalized y (start)
  final double radius;
  final double speed;   // upward drift per cycle
  final double phase;
  final double opacity;

  const _Particle({
    required this.x,
    required this.y,
    required this.radius,
    required this.speed,
    required this.phase,
    required this.opacity,
  });
}

// ── Particle painter ───────────────────────────────────────────────────────────
class _ParticlePainter extends CustomPainter {
  final List<_Particle> particles;
  final double progress;
  final Color pink;
  final Color purple;

  const _ParticlePainter({
    required this.particles,
    required this.progress,
    required this.pink,
    required this.purple,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < particles.length; i++) {
      final p = particles[i];
      // Drift upward, wrap around
      final driftY = (p.y - progress * p.speed * 12) % 1.0;
      final adjustedY = driftY < 0 ? driftY + 1.0 : driftY;

      // Gentle horizontal sway
      final swayX = p.x + math.sin(progress * math.pi * 2 + p.phase) * 0.018;

      final px = swayX * size.width;
      final py = adjustedY * size.height;

      // Alternate pink/purple tint per particle
      final color = i.isEven ? pink : purple;

      final paint = Paint()
        ..color = color.withOpacity(p.opacity * 0.9)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);

      canvas.drawCircle(Offset(px, py), p.radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlePainter old) {
    return old.progress != progress;
  }
}