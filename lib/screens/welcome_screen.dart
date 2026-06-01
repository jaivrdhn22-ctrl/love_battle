import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:flutter/services.dart';
import '../core/constants/app_routes.dart';

/// Welcome / Front Page — GLOBAL PREMIUM MINIMALIST EDITION
/// Design language: Calm luxury, soft romantic, Apple-level minimal
/// Dark-friendly background (global gradient), soft pink/lavender accents
/// Motion: Simple fade + scale entrance only (~700ms)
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
    with SingleTickerProviderStateMixin {
  bool _hasNavigated = false;

  late AnimationController _entranceCtrl;
  late Animation<double> _logoFade;
  late Animation<double> _logoScale;
  late Animation<double> _contentFade;
  late Animation<double> _contentSlide;
  late Animation<double> _buttonFade;

  // ── Brand colors ───────────────────────────────────────────────────────────
  static const _softPink     = Color(0xFFF0B6C8);
  static const _softLavender = Color(0xFFAEA4D8);
  static const _appleGray    = Color(0xFF6E6E73);

  @override
  void initState() {
    super.initState();

    _entranceCtrl = AnimationController(
      duration: const Duration(milliseconds: 700),
      vsync: this,
    );

    // Logo: fade + gentle scale-up
    _logoFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
      ),
    );
    _logoScale = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOutCubic),
      ),
    );

    // Title + subtitle block
    _contentFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.30, 0.80, curve: Curves.easeOut),
      ),
    );
    _contentSlide = Tween<double>(begin: 10.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.30, 0.80, curve: Curves.easeOutCubic),
      ),
    );

    // Button
    _buttonFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.55, 1.0, curve: Curves.easeOut),
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _entranceCtrl.forward();
    });

    if (widget.autoPass) {
      Future.delayed(const Duration(seconds: 2), () {
        if (!_hasNavigated && mounted) {
          _hasNavigated = true;
          AppNavigator.pushReplacementNamed(context, AppRoutes.home);
        }
      });
    }
  }

  @override
  void dispose() {
    _entranceCtrl.dispose();
    super.dispose();
  }

  void _navigateToVerification() {
    if (!_hasNavigated && mounted) {
      _hasNavigated = true;
      AppNavigator.pushReplacementNamed(context, AppRoutes.verification);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            // ── Soft corner atmosphere ─────────────────────────────────────
            _buildAtmosphere(size, isDark: isDark),

            // ── Main layout ────────────────────────────────────────────────
            SafeArea(
              child: Column(
                children: [
                  // Top breathing space
                  SizedBox(height: size.height * 0.06),

                  // Logo hero
                  Expanded(
                    flex: 5,
                    child: Center(
                      child: FadeTransition(
                        opacity: _logoFade,
                        child: ScaleTransition(
                          scale: _logoScale,
                          child: Image.asset(
                            'assets/images/meu_logo.png',
                            cacheWidth: 480,
                            height: size.height * 0.52,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Brand wordmark + divider + subtitle
                  Expanded(
                    flex: 3,
                    child: FadeTransition(
                      opacity: _contentFade,
                      child: AnimatedBuilder(
                        animation: _contentSlide,
                        builder: (_, child) => Transform.translate(
                          offset: Offset(0, _contentSlide.value),
                          child: child,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // ── meU Wordmark ───────────────────────────────
                            ShaderMask(
                              blendMode: BlendMode.srcIn,
                              shaderCallback: (bounds) =>
                                  const LinearGradient(
                                colors: [_softLavender, _softPink],
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                              ).createShader(bounds),
                              child: Text(
                                'meU',
                                style: TextStyle(
                                  fontSize: size.height * 0.068,
                                  fontWeight: FontWeight.w300,
                                  letterSpacing: -1.0,
                                  height: 1.0,
                                  color: Colors.white,
                                ),
                              ),
                            ),

                            SizedBox(height: size.height * 0.028),

                            // ── Divider + Heart ────────────────────────────
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  width: 48,
                                  height: 0.6,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Colors.transparent,
                                        _softLavender.withOpacity(0.45),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '♥',
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: _softPink.withOpacity(0.60),
                                    height: 1.0,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  width: 48,
                                  height: 0.6,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        _softLavender.withOpacity(0.45),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            SizedBox(height: size.height * 0.042),

                            // ── Subtitle ───────────────────────────────────
                            Text(
                              'just me and you',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? _softLavender.withOpacity(0.82)
                                    : const Color.fromARGB(255, 147, 131, 211)
                                        .withOpacity(0.70),
                                letterSpacing: 5.5,
                                height: 3.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // CTA button
                  if (!widget.autoPass)
                    FadeTransition(
                      opacity: _buttonFade,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: size.width * 0.08,
                        ),
                        child: _PremiumButton(
                          label: 'Continue',
                          onTap: _navigateToVerification,
                          softPink: _softPink,
                          softLavender: _softLavender,
                        ),
                      ),
                    ),

                  SizedBox(height: size.height * 0.05),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Soft radial atmosphere in corners ──────────────────────────────────────
  Widget _buildAtmosphere(Size size, {required bool isDark}) {
    final glowStrength = isDark ? 0.22 : 0.12;

    return Positioned.fill(
      child: Stack(
        children: [
          // Top-left blush
          Positioned(
            top: -size.width * 0.2,
            left: -size.width * 0.2,
            child: Container(
              width: size.width * 0.75,
              height: size.width * 0.75,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _softPink.withOpacity(glowStrength),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // Bottom-right lavender
          Positioned(
            bottom: -size.width * 0.2,
            right: -size.width * 0.2,
            child: Container(
              width: size.width * 0.75,
              height: size.width * 0.75,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _softLavender.withOpacity(glowStrength),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Premium CTA Button ─────────────────────────────────────────────────────────
class _PremiumButton extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  final Color softPink;
  final Color softLavender;

  const _PremiumButton({
    required this.label,
    required this.onTap,
    required this.softPink,
    required this.softLavender,
  });

  @override
  State<_PremiumButton> createState() => _PremiumButtonState();
}

class _PremiumButtonState extends State<_PremiumButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: AnimatedOpacity(
          opacity: _pressed ? 0.88 : 1.0,
          duration: const Duration(milliseconds: 100),
          child: Container(
            width: double.infinity,
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: LinearGradient(
                colors: [widget.softLavender, widget.softPink],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: widget.softPink.withOpacity(0.28),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Center(
              child: Text(
                'Continue',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}