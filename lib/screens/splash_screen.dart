import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'welcome_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// meU — Splash Screen  (production-refined)
//
// Design intent:
//   A single, living organism appears on screen. The logo blooms first,
//   roots itself with a stem, exhales two leaves, then the name surfaces
//   quietly. No element is decorative — everything is connected.
//
// Animation philosophy:
//   • Each stage overlaps slightly with the next (organic handoff, not staged)
//   • easeOutCubic for growth / emergence (feels natural, not mechanical)
//   • easeOut for fades (crisp arrivals, weightless)
//   • Slight upward optical bias in composition (feels grounded, not floating)
// ─────────────────────────────────────────────────────────────────────────────

class SplashScreen extends StatefulWidget {
  final bool autoNavigateToWelcome;

  const SplashScreen({
    super.key,
    this.autoNavigateToWelcome = true,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  // Total runtime. Generous enough to feel unhurried.
  static const Duration _totalDuration = Duration(milliseconds: 3000);

  // ── Spacing constants (optical, not mathematical) ─────────────────────────
  static const double _logoSize       = 138.0;
  static const double _stemTopGap     = 4.0;   // Logo → stem (tight, connected)
  static const double _stemMaxHeight  = 70.0;
  static const double _leavesBranch   = 24.0;  // Px down stem where leaves emerge
  static const double _stemToTextGap  = 20.0;  // Stem bottom → text baseline
  static const double _compositionW   = 200.0;
  static const double _compositionH   =
      _logoSize + _stemTopGap + _stemMaxHeight + _stemToTextGap + 50.0;

  // Optical upward shift: anchors the composition ~8% above true center.
  // Makes the screen feel grounded rather than floating.
  static const double _verticalBias = -28.0;

  // ── Color palette ─────────────────────────────────────────────────────────
  static const Color _bg0          = Color(0xFF0D0D13);
  static const Color _bg1          = Color(0xFF141320);
  static const Color _stemGreen    = Color(0xFF6FBF73);
  static const Color _gradientPink = Color(0xFFFF6B9D);
  static const Color _gradientPurple = Color(0xFFAA6AFF);

  // ── Animations ────────────────────────────────────────────────────────────
  late final AnimationController _ctrl;

  // Logo: blooms in — opacity leads, scale follows slightly longer
  late final Animation<double> _logoOpacity;
  late final Animation<double> _logoScale;

  // Stem: grows downward from logo base
  late final Animation<double> _stemH;

  // Leaves: emerge from stem node, tiny spring overshoot for organic feel
  late final Animation<double> _leafOpacity;
  late final Animation<double> _leafScale;

  // Wordmark: rises and fades in last — the quiet reveal
  late final Animation<double> _textOpacity;
  late final Animation<Offset> _textRise;

  @override
  void initState() {
    super.initState();

    _ctrl = AnimationController(vsync: this, duration: _totalDuration);

    // ── Logo (t 0.00 → 0.38) ─────────────────────────────────────────────
    // Opacity: fast, easeOut — arrives crisply then settles
    _logoOpacity = _tween(0.0, 1.0, 0.00, 0.35, Curves.easeOut);

    // Scale: slightly longer interval — logo "lands" after it appears
    _logoScale = _tween(0.93, 1.0, 0.00, 0.42, Curves.easeOutCubic);

    // ── Stem (t 0.34 → 0.63) ─────────────────────────────────────────────
    // Overlaps with logo tail so the stem feels like a continuation,
    // not a separate beat.
    _stemH = _tween(0.0, _stemMaxHeight, 0.34, 0.63, Curves.easeOutCubic);

    // ── Leaves (t 0.58 → 0.80) ───────────────────────────────────────────
    // Start before stem fully settles — organic, not staged.
    // easeOutBack gives a micro-overshoot that reads as "alive".
    _leafOpacity = _tween(0.0, 1.0, 0.60, 0.80, Curves.easeOut);
    _leafScale   = _tween(0.72, 1.0, 0.58, 0.82, Curves.easeOutBack);

    // ── Wordmark (t 0.76 → 1.00) ─────────────────────────────────────────
    // Last to appear. The name feels earned after watching the organism grow.
    _textOpacity = _tween(0.0, 1.0, 0.78, 1.00, Curves.easeOut);
    _textRise    = Tween<Offset>(
      begin: const Offset(0.0, 0.18),
      end:   Offset.zero,
    ).animate(CurvedAnimation(
      parent: _ctrl,
      curve:  const Interval(0.76, 1.00, curve: Curves.easeOutCubic),
    ));

    _ctrl.forward();
    if (widget.autoNavigateToWelcome) _scheduleExit();
  }

  // Helper: builds a double animation with a single call
  Animation<double> _tween(
    double begin, double end,
    double t0, double t1,
    Curve curve,
  ) =>
      Tween<double>(begin: begin, end: end).animate(
        CurvedAnimation(
          parent: _ctrl,
          curve:  Interval(t0, t1, curve: curve),
        ),
      );

  Future<void> _scheduleExit() async {
    await Future.delayed(_totalDuration);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration:        const Duration(milliseconds: 480),
        reverseTransitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, __, ___) => const WelcomeScreen(),
        transitionsBuilder: (_, anim, __, child) => FadeTransition(
          // easeIn on exit: screen dims gently before handing off
          opacity: CurvedAnimation(parent: anim, curve: Curves.easeIn),
          child: child,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Solid bg colour prevents flash on first frame before gradient paints
      backgroundColor: _bg0,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [_bg0, _bg1],
            begin: Alignment.topCenter,
            end:   Alignment.bottomCenter,
          ),
        ),
        child: Center(
          child: Transform.translate(
            offset: const Offset(0, _verticalBias),
            child: AnimatedBuilder(
              animation: _ctrl,
              // child: null — all animated children rebuild with _ctrl,
              // but because they read values directly, Flutter only repaints
              // what changed. No unnecessary subtree rebuilds.
              builder: (context, _) => _buildComposition(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildComposition() {
    return SizedBox(
      width:  _compositionW,
      height: _compositionH,
      child: Stack(
        alignment:    Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          _buildLogo(),
          _buildStem(),
          _buildLeaves(),
          _buildWordmark(),
        ],
      ),
    );
  }

  // ── Logo ──────────────────────────────────────────────────────────────────
  Widget _buildLogo() {
    return Positioned(
      top: 0,
      child: Opacity(
        opacity: _logoOpacity.value,
        child: Transform.scale(
          scale: _logoScale.value,
          child: Image.asset(
            'assets/images/meu_logo..png',
            width:          _logoSize,
            height:         _logoSize,
            fit:            BoxFit.contain,
            // HIGH for crisp rendering at all pixel densities.
            // Especially important on 3× screens.
            filterQuality:  FilterQuality.high,
          ),
        ),
      ),
    );
  }

  // ── Stem ──────────────────────────────────────────────────────────────────
  // 1.5px wide — any thicker reads as a border, thinner disappears.
  // Gradient fades toward the tip: root is confident, tip is delicate.
  Widget _buildStem() {
    return Positioned(
      top: _logoSize + _stemTopGap,
      child: Container(
        width:  1.5,
        height: _stemH.value,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              _stemGreen.withOpacity(0.82),
              _stemGreen.withOpacity(0.30),
            ],
            begin: Alignment.topCenter,
            end:   Alignment.bottomCenter,
          ),
          borderRadius: const BorderRadius.all(Radius.circular(99)),
        ),
      ),
    );
  }

  // ── Leaves ────────────────────────────────────────────────────────────────
  // Positioned at a fixed stem node (not the midpoint, but 1/3 down).
  // Each leaf rotates from its inner tip — the point touching the stem —
  // so the pivot feels botanical rather than arbitrary.
  Widget _buildLeaves() {
    // Leaves are visible only once stem has grown past their branch point
    final double stemProgress = _stemH.value;
    if (stemProgress < _leavesBranch) return const SizedBox.shrink();

    return Positioned(
      top: _logoSize + _stemTopGap + _leavesBranch,
      child: Opacity(
        opacity: _leafOpacity.value,
        child: Transform.scale(
          scale:     _leafScale.value,
          alignment: Alignment.topCenter,
          child: SizedBox(
            width:  54,
            height: 22,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Left leaf — rotates from its right edge (stem contact point)
                Positioned(
                  left: 1,
                  top:  6,
                  child: Transform.rotate(
                    angle:     -24 * math.pi / 180,
                    alignment: Alignment.centerRight,
                    child: _leaf(),
                  ),
                ),
                // Right leaf — rotates from its left edge
                Positioned(
                  right: 1,
                  top:   6,
                  child: Transform.rotate(
                    angle:     24 * math.pi / 180,
                    alignment: Alignment.centerLeft,
                    child: _leaf(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Individual leaf — pill shaped, consistent with stem colour family
  Widget _leaf() => Container(
        width:  14,
        height: 7,
        decoration: BoxDecoration(
          color:         _stemGreen.withOpacity(0.80),
          borderRadius:  BorderRadius.circular(20),
        ),
      );

  // ── Wordmark ──────────────────────────────────────────────────────────────
  Widget _buildWordmark() {
    return Positioned(
      top: _logoSize + _stemTopGap + _stemMaxHeight + _stemToTextGap,
      child: FadeTransition(
        opacity: _textOpacity,
        child: SlideTransition(
          position: _textRise,
          child: ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => const LinearGradient(
              colors: [_gradientPink, _gradientPurple],
              begin:  Alignment.centerLeft,
              end:    Alignment.centerRight,
            ).createShader(bounds),
            child: Text(
              'meU',
              style: GoogleFonts.playfairDisplay(
                fontSize:      36,
                // w500 is lighter than w600 — reads as "quiet confidence"
                fontWeight:    FontWeight.w500,
                // Slightly wider tracking opens the name up; feels editorial
                letterSpacing: 1.6,
                height:        1.0,
                color:         Colors.white, // masked by ShaderMask
              ),
            ),
          ),
        ),
      ),
    );
  }
}