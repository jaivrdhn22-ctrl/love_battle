import 'package:flutter/material.dart';

class BootShellScreen extends StatefulWidget {
  final VoidCallback? onComplete;

  const BootShellScreen({super.key, this.onComplete});

  @override
  State<BootShellScreen> createState() => _BootShellScreenState();
}

class _BootShellScreenState extends State<BootShellScreen>
    with TickerProviderStateMixin {
  static const Color _pink = Color(0xFFFF4D8D);
  static const Color _purple = Color(0xFFB14EFF);

  // Primary intro controller — 1600ms total
  late final AnimationController _introController;

  // Dedicated float controller — loops indefinitely
  late final AnimationController _floatController;

  // ── Logo ──────────────────────────────────────────────
  late final Animation<double> _logoOpacity;
  late final Animation<double> _logoScale;   // TweenSequence: impact + settle

  // ── Float ─────────────────────────────────────────────
  late final Animation<double> _floatY;

  // ── Name ──────────────────────────────────────────────
  late final Animation<double> _nameOpacity;
  late final Animation<double> _nameYOffset;
  late final Animation<double> _nameScale;

  // ── Tagline ───────────────────────────────────────────
  late final Animation<double> _taglineOpacity;

  // Total intro duration in ms — used for interval math
  static const double _kDuration = 1600.0;

  @override
  void initState() {
    super.initState();

    // ── Intro controller ──────────────────────────────────
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );

    // Shared iOS-flavour curve
    const Curve _ios = Cubic(0.2, 0.8, 0.2, 1.0);

    // Logo fade-in (0 → 400ms)
    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: Interval(0.0, 400 / _kDuration, curve: _ios),
      ),
    );

    // Logo scale — TweenSequence for "impact + settle"
    // Phase 1: 1.35 → 0.96  fast easeOut  (0 → 500ms)
    // Phase 2: 0.96 → 1.00  slow easeOut  (500 → 900ms)
    _logoScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.35, end: 0.96)
            .chain(CurveTween(curve: Cubic(0.2, 0.8, 0.2, 1.0))),
        weight: 500,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.96, end: 1.00)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 400,
      ),
      // Hold at 1.0 for the remainder so the animation doesn't jump
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 700,
      ),
    ]).animate(_introController);

    // Name — starts at 800ms, ends at 1350ms
    _nameOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: Interval(800 / _kDuration, 1350 / _kDuration, curve: _ios),
      ),
    );

    _nameYOffset = Tween<double>(begin: 8.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: Interval(800 / _kDuration, 1350 / _kDuration, curve: _ios),
      ),
    );

    // Subtle scale: 0.95 → 1.0
    _nameScale = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: Interval(800 / _kDuration, 1350 / _kDuration, curve: _ios),
      ),
    );

    // Tagline — starts at 1100ms
    _taglineOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: Interval(1100 / _kDuration, 1.0, curve: _ios),
      ),
    );

    // ── Float controller (loops forever, starts after logo settles) ──
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    // translateY: 0 → -3 → 0  (reverse loop)
    _floatY = Tween<double>(begin: 0.0, end: -3.0).animate(
      CurvedAnimation(
        parent: _floatController,
        curve: Curves.easeInOut,
      ),
    );

    // Run intro, then kick off the float loop
    _introController.forward().whenComplete(() {
      if (!mounted) return;
      _floatController.repeat(reverse: true);
      widget.onComplete?.call();
    });
  }

  @override
  void dispose() {
    _introController.dispose();
    _floatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final logoSize = size.height * 0.28;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final taglineColor = isDark ? Colors.white70 : Colors.black54;

    // Background gradient: very subtle top→bottom depth shift.
    // On light mode we keep it near-white so the gradient is imperceptible
    // but the Scaffold's background is still consistent.
    final gradientColors = isDark
        ? [const Color(0xFF0F0F14), const Color(0xFF0A0A0F)]
        : [const Color(0xFFFFFFFF), const Color(0xFFF5F5F8)];

    return Scaffold(
      // Transparent so the Container gradient shows through fully
      backgroundColor: Colors.transparent,
      body: SizedBox.expand(
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradientColors,
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: AnimatedBuilder(
            animation: Listenable.merge([_introController, _floatController]),
            builder: (context, _) {
              return Column(
                children: [
                  const Spacer(flex: 2),
                  Transform.translate(
                    offset: const Offset(0, -20),
                    child: Opacity(
                      opacity: _logoOpacity.value,
                      child: Transform.translate(
                        offset: Offset(0, _floatY.value),
                        child: Transform.scale(
                          scale: _logoScale.value,
                          child: Image.asset(
                            'assets/images/meu_logo.png',
                            width: logoSize,
                            height: logoSize,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: size.height * 0.02),
                  Opacity(
                    opacity: _nameOpacity.value,
                    child: Transform.translate(
                      offset: Offset(0, _nameYOffset.value),
                      child: Transform.scale(
                        scale: _nameScale.value,
                        child: ShaderMask(
                          blendMode: BlendMode.srcIn,
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [_pink, _purple],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ).createShader(bounds),
                          child: Text(
                            'meU',
                            style: TextStyle(
                              fontSize: size.height * 0.04,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.5,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: size.height * 0.008),
                  Opacity(
                    opacity: _taglineOpacity.value,
                    child: Text(
                      'just ME and YOU',
                      style: TextStyle(
                        fontSize: size.height * 0.018,
                        fontWeight: FontWeight.w400,
                        letterSpacing: 0.5,
                        color: taglineColor,
                      ),
                    ),
                  ),
                  const Spacer(flex: 3),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}