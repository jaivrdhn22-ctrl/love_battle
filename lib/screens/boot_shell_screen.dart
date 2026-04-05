import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// meU — Cinematic Splash Screen
///
/// Animation timeline (~2.5s total):
///   0ms        → Scene starts dark
///   0–900ms    → Logo fades in + scales up (easeOutCubic)
///   400–1600ms → Glow breathes softly (opacity 0.15 → 0.38, loop x1)
///   900–1500ms → "meU" wordmark fades in + floats up 8px
///   1500–2100ms→ Hold — stable, cinematic stillness
///   2100ms+    → Hand off to app router (caller's responsibility)
///
/// Drop-in replacement for BootShellScreen.
/// Does NOT touch routing, Firebase, or any app logic.
class BootShellScreen extends StatefulWidget {
  /// Called once the splash sequence completes.
  /// Wire this to your existing app router / auth gate.
  final VoidCallback? onComplete;

  const BootShellScreen({super.key, this.onComplete});

  @override
  State<BootShellScreen> createState() => _BootShellScreenState();
}

class _BootShellScreenState extends State<BootShellScreen>
    with TickerProviderStateMixin {
  // ── Controllers ────────────────────────────────────────────────────────────

  /// Drives logo opacity + scale entrance (900ms)
  late final AnimationController _logoCtrl;

  /// Drives glow breathing (700ms, plays once forward)
  late final AnimationController _glowCtrl;

  /// Drives wordmark entrance (600ms, starts at 900ms)
  late final AnimationController _wordCtrl;

  // ── Animations ─────────────────────────────────────────────────────────────

  late final Animation<double> _logoOpacity;
  late final Animation<double> _logoScale;
  late final Animation<double> _glowOpacity;
  late final Animation<double> _wordOpacity;
  late final Animation<Offset> _wordSlide;

  // ── Brand colors ───────────────────────────────────────────────────────────

  static const Color _bgDeep = Color(0xFF0F0F14);
  static const Color _bgMid = Color(0xFF1A1A22);
  static const Color _pink = Color(0xFFFF4D8D);
  static const Color _violet = Color(0xFFB14EFF);
  static const Color _glowColor = Color(0xFFD066CC); // blend of pink+violet

  @override
  void initState() {
    super.initState();

    // Lock status bar to transparent for full-bleed feel
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ));

    _buildControllers();
    _buildAnimations();
    _startSequence();
  }

  void _buildControllers() {
    _logoCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _wordCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
  }

  void _buildAnimations() {
    // Logo: 0 → 1 opacity, 0.85 → 1.0 scale — easeOutCubic feels intentional
    const logoEase = Cubic(0.33, 1.0, 0.68, 1.0); // easeOutCubic

    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _logoCtrl, curve: logoEase),
    );

    _logoScale = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _logoCtrl, curve: logoEase),
    );

    // Glow: breathes from 0.15 → 0.38 — subtle, not flashy
    _glowOpacity = Tween<double>(begin: 0.15, end: 0.38).animate(
      CurvedAnimation(parent: _glowCtrl, curve: Curves.easeInOut),
    );

    // Wordmark: fades in + floats up 8 logical pixels
    const wordEase = Cubic(0.25, 1.0, 0.5, 1.0); // easeOutQuart

    _wordOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _wordCtrl, curve: wordEase),
    );

    // Slide from 8px below → origin (using fractional offset: 8px ÷ ~800px ≈ 0.01)
    _wordSlide = Tween<Offset>(
      begin: const Offset(0, 0.022), // ~8px upward travel
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _wordCtrl, curve: wordEase));
  }

  Future<void> _startSequence() async {
    // Brief buffer so first frame renders before animation fires
    await Future.delayed(const Duration(milliseconds: 80));

    // 1. Logo entrance
    _logoCtrl.forward();

    // 2. Glow breathes in parallel, slight head-start after logo begins
    await Future.delayed(const Duration(milliseconds: 300));
    _glowCtrl.forward();

    // 3. Wordmark — appears after logo is largely settled
    await Future.delayed(const Duration(milliseconds: 600)); // 300+600 = 900ms total
    _wordCtrl.forward();

    // 4. Hold — let the composition breathe
    await Future.delayed(const Duration(milliseconds: 1100));

    // 5. Hand off (caller routes to auth gate / home)
    widget.onComplete?.call();
  }

  @override
  void dispose() {
    _logoCtrl.dispose();
    _glowCtrl.dispose();
    _wordCtrl.dispose();
    super.dispose();
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgDeep,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bgDeep, _bgMid],
            stops: [0.0, 1.0],
          ),
        ),
        child: Center(
          child: AnimatedBuilder(
            animation: Listenable.merge([_logoCtrl, _glowCtrl, _wordCtrl]),
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Logo + Glow stack ──────────────────────────────────────
                SizedBox(
                  width: 120,
                  height: 120,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Glow layer — rendered behind the logo mark
                      Opacity(
                        opacity: _glowOpacity.value,
                        child: Container(
                          width: 110,
                          height: 110,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: _glowColor,
                                blurRadius: 60,
                                spreadRadius: 12,
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Logo mark — opacity + scale entrance
                      Opacity(
                        opacity: _logoOpacity.value,
                        child: Transform.scale(
                          scale: _logoScale.value,
                          child: const _LogoMark(),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ── Wordmark ───────────────────────────────────────────────
                FractionalTranslation(
                  translation: _wordSlide.value,
                  child: Opacity(
                    opacity: _wordOpacity.value,
                    child: const _Wordmark(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Logo Mark ─────────────────────────────────────────────────────────────────
//
// A minimal "meU" monogram rendered as a gradient circle.
// Replace the CustomPainter with your actual SVG/logo asset if available.

class _LogoMark extends StatelessWidget {
  const _LogoMark();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(88, 88),
      painter: _LogoPainter(),
    );
  }
}

class _LogoPainter extends CustomPainter {
  static const _pink = Color(0xFFFF4D8D);
  static const _violet = Color(0xFFB14EFF);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // ── Gradient fill circle ─────────────────────────────────────────────
    final gradientPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_pink, _violet],
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, radius, gradientPaint);

    // ── Thin inner ring (gives depth without blur cost) ──────────────────
    final ringPaint = Paint()
      ..color = Colors.white.withOpacity(0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    canvas.drawCircle(center, radius - 2, ringPaint);

    // ── "m" letterform ───────────────────────────────────────────────────
    final textPainter = TextPainter(
      text: const TextSpan(
        text: 'm',
        style: TextStyle(
          color: Colors.white,
          fontSize: 36,
          fontWeight: FontWeight.w300,
          letterSpacing: -1,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    textPainter.paint(
      canvas,
      Offset(
        center.dx - textPainter.width / 2,
        center.dy - textPainter.height / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ── Wordmark ──────────────────────────────────────────────────────────────────

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  static const _pink = Color(0xFFFF4D8D);
  static const _violet = Color(0xFFB14EFF);

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => const LinearGradient(
        colors: [_pink, _violet],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(bounds),
      child: const Text(
        'meU',
        style: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w200, // ultra-light = luxury
          letterSpacing: 6,           // generous tracking = premium
          color: Colors.white,        // ShaderMask replaces this
        ),
      ),
    );
  }
}