import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart';

/// Cinematic 2-second universe reveal screen after onboarding.
/// Features: animated gradient background, floating particles,
/// breathing text, soft glow orb — all fully theme-adaptive.
class UniverseScreen extends StatefulWidget {
  const UniverseScreen({super.key});

  @override
  State<UniverseScreen> createState() => _UniverseScreenState();
}

class _UniverseScreenState extends State<UniverseScreen>
    with TickerProviderStateMixin {
  // ── Controllers ──────────────────────────────────────────────────────────
  /// One-shot: fade-in on entry, reverse before navigation.
  late AnimationController _fadeController;

  /// Continuous loop: drives breathing, particles, and orb pulse.
  late AnimationController _loopController;

  // ── Derived animations ────────────────────────────────────────────────────
  late Animation<double> _fadeAnimation;
  late Animation<double> _slideAnimation;   // text slides up on entry
  late Animation<double> _breathAnimation;  // 1.0 → 1.04 → 1.0
  late Animation<double> _orbPulse;         // 0.85 → 1.15 → 0.85

  bool _hasNavigated = false;

  // ── Particles ─────────────────────────────────────────────────────────────
  static const int _particleCount = 12;
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();

    // Subtle haptic moment on screen arrival
    HapticFeedback.lightImpact();

    // ── Seed particles once ───────────────────────────────────────────────
    final rng = math.Random();
    _particles = List.generate(_particleCount, (_) {
      return _Particle(
        x:       rng.nextDouble(),
        y:       rng.nextDouble(),
        radius:  rng.nextDouble() * 2.5 + 1.5,        // 1.5 – 4 px
        speed:   rng.nextDouble() * 0.25 + 0.08,       // slow upward
        drift:   (rng.nextDouble() - 0.5) * 0.08,      // gentle x sway
        opacity: rng.nextDouble() * 0.14 + 0.04,       // 0.04 – 0.18
        phase:   rng.nextDouble(),                      // stagger timing
      );
    });

    // ── Fade controller (one-shot, 400 ms) ───────────────────────────────
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve:  Curves.easeInOut,
    );

    _slideAnimation = Tween<double>(begin: 24.0, end: 0.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOut),
    );

    // ── Loop controller (3 s cycle, repeats) ─────────────────────────────
    _loopController = AnimationController(
      duration: const Duration(milliseconds: 3000),
      vsync: this,
    )..repeat(reverse: true);

    _breathAnimation = Tween<double>(begin: 1.0, end: 1.04).animate(
      CurvedAnimation(parent: _loopController, curve: Curves.easeInOut),
    );

    _orbPulse = Tween<double>(begin: 0.85, end: 1.15).animate(
      CurvedAnimation(parent: _loopController, curve: Curves.easeInOut),
    );

    // ── Kick off entrance ─────────────────────────────────────────────────
    _fadeController.forward();

    // ── Navigate after 2 s (original logic preserved) ────────────────────
    Future.delayed(const Duration(seconds: 2), () {
      if (!_hasNavigated && mounted) {
        _fadeController.reverse().then((_) async {
          if (!_hasNavigated && mounted) {
            _hasNavigated = true;
            AppNavigator.pushReplacementNamed(context, AppRoutes.home);
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _loopController.dispose();
    super.dispose();
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final cs      = Theme.of(context).colorScheme;
    final isDark  = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      // Let our painted background show — no opaque scaffold color.
      backgroundColor: cs.background,
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: Stack(
          children: [
            // Layer 1 – Gradient background
            _Background(isDark: isDark, cs: cs),

            // Layer 2 – Animated particles (repaint-scoped)
            AnimatedBuilder(
              animation: _loopController,
              builder: (_, __) => CustomPaint(
                painter: _ParticlePainter(
                  particles: _particles,
                  progress:  _loopController.value,
                  color:     isDark
                      ? AppThemeKit.lavender
                      : cs.primary,
                ),
                size: MediaQuery.of(context).size,
              ),
            ),

            // Layer 3 – Soft vignette (edges darker)
            _Vignette(isDark: isDark, cs: cs),

            // Layer 4 – Central glow orb + text
            AnimatedBuilder(
              animation: Listenable.merge([_fadeController, _loopController]),
              builder: (_, __) => _CenterContent(
                cs:           cs,
                isDark:       isDark,
                slideOffset:  _slideAnimation.value,
                breathScale:  _breathAnimation.value,
                orbScale:     _orbPulse.value,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Particle data model
// ─────────────────────────────────────────────────────────────────────────────

class _Particle {
  final double x;
  final double y;
  final double radius;
  final double speed;
  final double drift;
  final double opacity;
  final double phase;

  const _Particle({
    required this.x,
    required this.y,
    required this.radius,
    required this.speed,
    required this.drift,
    required this.opacity,
    required this.phase,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Particle painter — repaints only when progress changes
// ─────────────────────────────────────────────────────────────────────────────

class _ParticlePainter extends CustomPainter {
  final List<_Particle> particles;
  final double progress;
  final Color color;

  const _ParticlePainter({
    required this.particles,
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      // Upward drift with looping — particle re-enters from bottom when y < 0
      final rawY = (p.y - progress * p.speed + p.phase) % 1.0;
      final y    = rawY < 0 ? rawY + 1.0 : rawY;

      // Gentle horizontal sway using sine
      final x    = p.x +
          math.sin(progress * math.pi * 2.0 + p.phase * math.pi) * p.drift;

      canvas.drawCircle(
        Offset(x * size.width, y * size.height),
        p.radius,
        Paint()
          ..color = color.withOpacity(p.opacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
      );
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter old) =>
      old.progress != progress || old.color != color;
}

// ─────────────────────────────────────────────────────────────────────────────
// Background — theme-aware radial gradient
// ─────────────────────────────────────────────────────────────────────────────

class _Background extends StatelessWidget {
  final bool isDark;
  final ColorScheme cs;

  const _Background({required this.isDark, required this.cs});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          // Outer base fill so background is never transparent
          color: cs.background,
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 1.3,
            colors: isDark
                ? [
                    AppThemeKit.lavender.withOpacity(0.18),
                    cs.background,
                    cs.shadow.withOpacity(0.95),
                  ]
                : [
                    AppThemeKit.lavender.withOpacity(0.22),
                    cs.background,
                    cs.surfaceVariant.withOpacity(0.6),
                  ],
            stops: const [0.0, 0.45, 1.0],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Vignette — soft edges for depth / cinematic feel
// ─────────────────────────────────────────────────────────────────────────────

class _Vignette extends StatelessWidget {
  final bool isDark;
  final ColorScheme cs;

  const _Vignette({required this.isDark, required this.cs});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 0.95,
            colors: [
              Colors.transparent,
              (isDark ? cs.shadow : cs.background).withOpacity(0.55),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Central content — orb + headline + subtext
// ─────────────────────────────────────────────────────────────────────────────

class _CenterContent extends StatelessWidget {
  final ColorScheme cs;
  final bool isDark;
  final double slideOffset;
  final double breathScale;
  final double orbScale;

  const _CenterContent({
    required this.cs,
    required this.isDark,
    required this.slideOffset,
    required this.breathScale,
    required this.orbScale,
  });

  @override
  Widget build(BuildContext context) {
    final glowColor = isDark
        ? AppThemeKit.lavender.withOpacity(0.55)
        : cs.primary.withOpacity(0.35);

    return Center(
      child: Transform.translate(
        offset: Offset(0, slideOffset),
        child: Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: AppThemeKit.spacingXL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Glow orb ────────────────────────────────────────────────
              Transform.scale(
                scale: orbScale,
                child: SizedBox(
                  width: 88,
                  height: 88,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Outer soft glow
                      Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              glowColor,
                              glowColor.withOpacity(0.0),
                            ],
                          ),
                        ),
                      ),
                      // Inner luminous core
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              isDark
                                  ? AppThemeKit.lavender.withOpacity(0.9)
                                  : cs.primary.withOpacity(0.7),
                              isDark
                                  ? AppThemeKit.lavender.withOpacity(0.0)
                                  : cs.primary.withOpacity(0.0),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: isDark
                                  ? AppThemeKit.lavender.withOpacity(0.45)
                                  : cs.primary.withOpacity(0.30),
                              blurRadius: 24,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // ── Headline — breathing scale ───────────────────────────────
              Transform.scale(
                scale: breathScale,
                child: Text(
                  'Your universe is aligning…',
                  textAlign: TextAlign.center,
                  style: AppThemeKit.headlineMedium(context).copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                    color: cs.onBackground,
                    shadows: [
                      Shadow(
                        color: isDark
                            ? AppThemeKit.lavender.withOpacity(0.6)
                            : cs.primary.withOpacity(0.35),
                        blurRadius: 22,
                        offset: Offset.zero,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // ── Subtext — no breathing, stays stable ────────────────────
              Text(
                'Preparing your first connections',
                textAlign: TextAlign.center,
                style: AppThemeKit.bodyMedium(context).copyWith(
                  color: cs.onSurfaceVariant.withOpacity(isDark ? 0.65 : 0.70),
                  letterSpacing: 0.25,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
