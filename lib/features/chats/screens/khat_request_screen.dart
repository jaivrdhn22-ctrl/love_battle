import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ─────────────────────────────────────────────────────────────────────────────
// DATA MODEL  (UI-only — wire to real model later)
// ─────────────────────────────────────────────────────────────────────────────

class KhatRequest {
  final String senderId;
  final String senderName;
  final String? senderAvatarUrl;
  final String message;
  final DateTime sentAt;

  const KhatRequest({
    required this.senderId,
    required this.senderName,
    this.senderAvatarUrl,
    required this.message,
    required this.sentAt,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// CONSTANTS
// ─────────────────────────────────────────────────────────────────────────────

class _C {
  // Background deep tones
  static const bg0 = Color(0xFF130818);
  static const bg1 = Color(0xFF1E0B2C);
  static const bg2 = Color(0xFF260E38);

  // Accent palette
  static const rose    = Color(0xFFE8709A);
  static const roseMid = Color(0xFFE88FB4);
  static const lavender = Color(0xFFB06ED4);
  static const gold    = Color(0xFFD4AF6A);
  static const goldLight = Color(0xFFE8CC8A);

  // Paper tones
  static const paper0 = Color(0xFFF8F1E7);
  static const paper1 = Color(0xFFF4ECE1);
  static const paperShadow = Color(0xFFD4B896);
  static const paperFold   = Color(0xFFCCAA80);
  static const ink         = Color(0xFF2C1F14);
  static const inkLight    = Color(0xFF5C4030);
  static const inkFaint    = Color(0xFF8C7060);
}

// ─────────────────────────────────────────────────────────────────────────────
// HELPERS
// ─────────────────────────────────────────────────────────────────────────────

String _timeAgo(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 60) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24)   return '${diff.inHours}h ago';
  if (diff.inDays == 1)    return 'yesterday';
  return '${diff.inDays}d ago';
}

// ─────────────────────────────────────────────────────────────────────────────
// SCREEN
// ─────────────────────────────────────────────────────────────────────────────

class KhatRequestScreen extends StatefulWidget {
  final KhatRequest request;

  /// Called when user taps Accept — navigate to ChatDetailScreen here.
  final VoidCallback? onAccept;

  /// Called when user taps Ignore — close request using existing logic here.
  final VoidCallback? onIgnore;

  final bool embedInModal;

  const KhatRequestScreen({
    super.key,
    required this.request,
    this.onAccept,
    this.onIgnore,
    this.embedInModal = false,
  });

  @override
  State<KhatRequestScreen> createState() => _KhatRequestScreenState();
}

class _KhatRequestScreenState extends State<KhatRequestScreen>
    with TickerProviderStateMixin {
  // ─── Phase ─────────────────────────────────────────────────────────────────
  _ScreenPhase _phase = _ScreenPhase.sealed;

  // ─── Ambient breathe (float + rotate on sealed envelope) ───────────────────
  late final AnimationController _breatheCtrl;
  late final Animation<double>   _breatheAnim;

  // ─── Wax seal fade-out before flap opens ───────────────────────────────────
  late final AnimationController _sealCtrl;
  late final Animation<double>   _sealAnim; // 1 → 0

  // ─── Flap rotation ─────────────────────────────────────────────────────────
  late final AnimationController _flapCtrl;
  late final Animation<double>   _flapAnim;

  // ─── Letter reveal ─────────────────────────────────────────────────────────
  late final AnimationController _letterCtrl;
  late final Animation<double>   _letterSlideAnim;
  late final Animation<double>   _letterFadeAnim;
  late final Animation<double>   _letterScaleAnim;

  // ─── Ambient glow pulse (always running) ───────────────────────────────────
  late final AnimationController _glowCtrl;
  late final Animation<double>   _glowAnim;

  // ─── Glow intensity boost during open transition ───────────────────────────
  late final AnimationController _glowBoostCtrl;
  late final Animation<double>   _glowBoostAnim;

  // ─── Button entrance ───────────────────────────────────────────────────────
  late final AnimationController _buttonCtrl;
  late final Animation<double>   _buttonAnim;

  // ─── Wax seal shimmer ──────────────────────────────────────────────────────
  late final AnimationController _shimmerCtrl;
  late final Animation<double>   _shimmerAnim;

  @override
  void initState() {
    super.initState();

    // Breathe  ──────────────────────────────────────────────────────────────
    _breatheCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat(reverse: true);
    _breatheAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _breatheCtrl, curve: Curves.easeInOut),
    );

    // Wax seal ──────────────────────────────────────────────────────────────
    _sealCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _sealAnim = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _sealCtrl, curve: Curves.easeOut),
    );

    // Flap ──────────────────────────────────────────────────────────────────
    _flapCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 820),
    );
    _flapAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _flapCtrl, curve: Curves.easeInOut),
    );

    // Letter ────────────────────────────────────────────────────────────────
    _letterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _letterSlideAnim = Tween<double>(begin: 70.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _letterCtrl,
        curve: const Interval(0.1, 1.0, curve: Curves.easeOutCubic),
      ),
    );
    _letterFadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _letterCtrl,
        curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
      ),
    );
    _letterScaleAnim = Tween<double>(begin: 0.91, end: 1.0).animate(
      CurvedAnimation(
        parent: _letterCtrl,
        curve: const Interval(0.0, 0.88, curve: Curves.easeOutCubic),
      ),
    );

    // Ambient glow ──────────────────────────────────────────────────────────
    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat(reverse: true);
    _glowAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _glowCtrl, curve: Curves.easeInOut),
    );

    // Glow boost ────────────────────────────────────────────────────────────
    _glowBoostCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _glowBoostAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _glowBoostCtrl, curve: Curves.easeOut),
    );

    // Buttons ───────────────────────────────────────────────────────────────
    _buttonCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _buttonAnim = CurvedAnimation(parent: _buttonCtrl, curve: Curves.easeOut);

    // Shimmer ───────────────────────────────────────────────────────────────
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _shimmerAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _shimmerCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _breatheCtrl.dispose();
    _sealCtrl.dispose();
    _flapCtrl.dispose();
    _letterCtrl.dispose();
    _glowCtrl.dispose();
    _glowBoostCtrl.dispose();
    _buttonCtrl.dispose();
    _shimmerCtrl.dispose();
    super.dispose();
  }

  // ─── Cinematic open sequence ────────────────────────────────────────────────

  Future<void> _openEnvelope() async {
    if (_phase != _ScreenPhase.sealed) return;
    HapticFeedback.mediumImpact();

    setState(() => _phase = _ScreenPhase.opening);

    // 1 — wax seal fades
    _sealCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 280));

    // 2 — flap opens
    _flapCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 380));

    // 3 — glow intensifies
    _glowBoostCtrl.forward();

    // 4 — letter rises
    _letterCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 260));

    if (mounted) setState(() => _phase = _ScreenPhase.open);

    await Future.delayed(const Duration(milliseconds: 480));

    // 5 — buttons appear
    if (mounted) {
      HapticFeedback.selectionClick();
      _buttonCtrl.forward();
    }
  }

  void _handleAccept() {
    HapticFeedback.heavyImpact();
    widget.onAccept?.call();
  }

  void _handleIgnore() {
    HapticFeedback.selectionClick();
    widget.onIgnore?.call();
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.embedInModal ? Colors.transparent : _C.bg0,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1 ─ Atmospheric background
          _AtmosphericBackground(
            glowAnim: _glowAnim,
            boostAnim: _glowBoostAnim,
          ),

          // 2 ─ Safe-area content
          SafeArea(
            child: Column(
              children: [
                _Header(onBack: () => Navigator.of(context).pop()),
                Expanded(
                  child: _phase == _ScreenPhase.open
                      ? _OpenState(
                          request: widget.request,
                          letterSlide: _letterSlideAnim,
                          letterFade: _letterFadeAnim,
                          letterScale: _letterScaleAnim,
                          buttonAnim: _buttonAnim,
                          onAccept: _handleAccept,
                          onIgnore: _handleIgnore,
                        )
                      : _SealedState(
                          phase: _phase,
                          breatheAnim: _breatheAnim,
                          flapAnim: _flapAnim,
                          sealAnim: _sealAnim,
                          shimmerAnim: _shimmerAnim,
                          request: widget.request,
                          onTap: _openEnvelope,
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PHASE ENUM
// ─────────────────────────────────────────────────────────────────────────────

enum _ScreenPhase { sealed, opening, open }

// ─────────────────────────────────────────────────────────────────────────────
// ATMOSPHERIC BACKGROUND
// ─────────────────────────────────────────────────────────────────────────────

class _AtmosphericBackground extends StatelessWidget {
  final Animation<double> glowAnim;
  final Animation<double> boostAnim;

  const _AtmosphericBackground({
    required this.glowAnim,
    required this.boostAnim,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return AnimatedBuilder(
      animation: Listenable.merge([glowAnim, boostAnim]),
      builder: (_, __) {
        final t = glowAnim.value;
        final boost = boostAnim.value;

        final roseAlpha = (0x30 + (0x28 * t) + (0x30 * boost)).round().clamp(0, 0xFF);
        final lavAlpha  = (0x28 + (0x20 * (1 - t)) + (0x28 * boost)).round().clamp(0, 0xFF);
        final centerAlpha = (0x15 + (0x18 * t) + (0x20 * boost)).round().clamp(0, 0xFF);

        return Container(
          color: _C.bg0,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Base dark gradient
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_C.bg1, _C.bg0, _C.bg2, _C.bg0],
                  ),
                ),
              ),
              // Top-left rose orb
              Positioned(
                top: -100,
                left: -80,
                child: _GlowOrb(
                  size: 440,
                  color: Color.fromARGB(roseAlpha, 0xE8, 0x70, 0x9A),
                ),
              ),
              // Bottom-right lavender orb
              Positioned(
                bottom: -120,
                right: -90,
                child: _GlowOrb(
                  size: 480,
                  color: Color.fromARGB(lavAlpha, 0xB0, 0x6E, 0xD4),
                ),
              ),
              // Centre soft halo
              Positioned(
                top: size.height * 0.28,
                left: size.width * 0.05,
                child: _GlowOrb(
                  size: 360,
                  color: Color.fromARGB(centerAlpha, 0xE8, 0xB4, 0xD0),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GlowOrb extends StatelessWidget {
  final double size;
  final Color color;
  const _GlowOrb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, Colors.transparent],
          ),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// HEADER
// ─────────────────────────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  final VoidCallback onBack;
  const _Header({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Back — glass circle
          GestureDetector(
            onTap: onBack,
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.07),
                border: Border.all(
                  color: Colors.white.withOpacity(0.13),
                  width: 1,
                ),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: Colors.white70,
                size: 15,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Khat',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                'A letter arrived for you.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Colors.white.withOpacity(0.45),
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SEALED STATE — sender preview + envelope
// ─────────────────────────────────────────────────────────────────────────────

class _SealedState extends StatelessWidget {
  final _ScreenPhase      phase;
  final Animation<double> breatheAnim;
  final Animation<double> flapAnim;
  final Animation<double> sealAnim;
  final Animation<double> shimmerAnim;
  final KhatRequest       request;
  final VoidCallback      onTap;

  const _SealedState({
    required this.phase,
    required this.breatheAnim,
    required this.flapAnim,
    required this.sealAnim,
    required this.shimmerAnim,
    required this.request,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Sender preview — emotional anticipation ──────────────────────────
          AnimatedOpacity(
            opacity: phase == _ScreenPhase.opening ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 350),
            child: _SenderPreview(request: request),
          ),

          const SizedBox(height: 36),

          // ── Envelope ─────────────────────────────────────────────────────────
          GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedBuilder(
              animation: Listenable.merge([breatheAnim, flapAnim]),
              builder: (_, __) {
                final b = breatheAnim.value;
                final floatY  = -9.0 * b;
                // gentle -2° → +2° sway
                final rotateZ = (0.035 * math.sin(b * math.pi)) ;
                final scale   = 1.0 + 0.012 * math.sin(b * math.pi);

                return Transform.translate(
                  offset: Offset(0, floatY),
                  child: Transform.rotate(
                    angle: rotateZ,
                    child: Transform.scale(
                      scale: scale,
                      child: _EnvelopeWidget(
                        flapProgress: flapAnim.value,
                        sealOpacity:  sealAnim.value,
                        shimmerAnim:  shimmerAnim,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 28),

          // ── "Tap to open" hint ────────────────────────────────────────────────
          AnimatedOpacity(
            opacity: phase == _ScreenPhase.opening ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 300),
            child: Column(
              children: [
                Text(
                  'Tap to open',
                  style: TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                    color: Colors.white.withOpacity(0.45),
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                _OrnamentalRule(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SENDER PREVIEW  (above envelope — emotional anticipation)
// ─────────────────────────────────────────────────────────────────────────────

class _SenderPreview extends StatelessWidget {
  final KhatRequest request;
  const _SenderPreview({required this.request});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Avatar with rose halo
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_C.roseMid, _C.lavender],
            ),
            boxShadow: [
              BoxShadow(
                color: _C.roseMid.withOpacity(0.45),
                blurRadius: 28,
                spreadRadius: 2,
              ),
            ],
            border: Border.all(
              color: Colors.white.withOpacity(0.22),
              width: 2,
            ),
          ),
          child: request.senderAvatarUrl != null
              ? ClipOval(
                  child: Image.network(
                    request.senderAvatarUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        _AvatarFallback(name: request.senderName),
                  ),
                )
              : _AvatarFallback(name: request.senderName),
        ),

        const SizedBox(height: 14),

        // Sender name — strong
        Text(
          request.senderName,
          style: const TextStyle(
            fontFamily: 'Georgia',
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: Colors.white,
            letterSpacing: 0.2,
          ),
        ),

        const SizedBox(height: 6),

        // Sub-label with mail icon
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.mail_outline_rounded,
                size: 12, color: _C.roseMid.withOpacity(0.75)),
            const SizedBox(width: 5),
            Text(
              'wrote you a Khat',
              style: TextStyle(
                fontSize: 13,
                color: _C.roseMid.withOpacity(0.75),
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ENVELOPE WIDGET
// ─────────────────────────────────────────────────────────────────────────────

class _EnvelopeWidget extends StatelessWidget {
  final double            flapProgress; // 0 → 1
  final double            sealOpacity;  // 1 → 0
  final Animation<double> shimmerAnim;

  const _EnvelopeWidget({
    required this.flapProgress,
    required this.sealOpacity,
    required this.shimmerAnim,
  });

  @override
  Widget build(BuildContext context) {
    // 15% smaller than original 280 × 190
    const w = 238.0;
    const h = 162.0;
    const flapH = 76.0;

    return SizedBox(
      width: w,
      height: h + flapH,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // ── Body ─────────────────────────────────────────────────────────────
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: _EnvelopeBody(width: w, height: h),
          ),

          // ── Inner shadow at top of body (depth illusion) ──────────────────────
          Positioned(
            bottom: h - 18,
            left: 0,
            right: 0,
            child: Container(
              height: 18,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.10),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // ── Wax seal ──────────────────────────────────────────────────────────
          Positioned(
            bottom: h / 2 - 22,
            left: w / 2 - 22,
            child: Opacity(
              opacity: sealOpacity.clamp(0.0, 1.0),
              child: _WaxSeal(shimmerAnim: shimmerAnim),
            ),
          ),

          // ── Flap ──────────────────────────────────────────────────────────────
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _EnvelopeFlap(
              width: w,
              flapH: flapH,
              flapProgress: flapProgress,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Envelope body ─────────────────────────────────────────────────────────────

class _EnvelopeBody extends StatelessWidget {
  final double width;
  final double height;
  const _EnvelopeBody({required this.width, required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_C.paper0, _C.paper1],
        ),
        boxShadow: [
          BoxShadow(
            color: _C.gold.withOpacity(0.22),
            blurRadius: 36,
            spreadRadius: 1,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.32),
            blurRadius: 60,
            offset: const Offset(0, 24),
          ),
          // Edge highlight top
          BoxShadow(
            color: Colors.white.withOpacity(0.35),
            blurRadius: 0,
            spreadRadius: 0,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: _C.gold.withOpacity(0.55),
          width: 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: CustomPaint(
          size: Size(width, height),
          painter: _EnvelopeFoldPainter(),
        ),
      ),
    );
  }
}

// ── Fold lines painter ────────────────────────────────────────────────────────

class _EnvelopeFoldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final faint = Paint()
      ..color = _C.paperFold.withOpacity(0.28)
      ..strokeWidth = 0.7
      ..style = PaintingStyle.stroke;

    // Left diagonal fold
    canvas.drawLine(Offset(0, s.height), Offset(s.width / 2, s.height * 0.48), faint);
    // Right diagonal fold
    canvas.drawLine(Offset(s.width, s.height), Offset(s.width / 2, s.height * 0.48), faint);

    // Subtle paper grain (horizontal lines, very faint)
    final grain = Paint()
      ..color = _C.paperFold.withOpacity(0.06)
      ..strokeWidth = 0.5;

    for (var i = 0; i < 8; i++) {
      final y = s.height * 0.55 + i * 10.0;
      canvas.drawLine(Offset(s.width * 0.12, y), Offset(s.width * 0.88, y), grain);
    }
  }

  @override
  bool shouldRepaint(_EnvelopeFoldPainter old) => false;
}

// ── Flap ──────────────────────────────────────────────────────────────────────

class _EnvelopeFlap extends StatelessWidget {
  final double width;
  final double flapH;
  final double flapProgress;
  const _EnvelopeFlap(
      {required this.width,
      required this.flapH,
      required this.flapProgress});

  @override
  Widget build(BuildContext context) {
    final angle = -math.pi * flapProgress;
    return Transform(
      alignment: Alignment.bottomCenter,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0008)
        ..rotateX(angle),
      child: CustomPaint(
        size: Size(width, flapH),
        painter: _FlapPainter(),
      ),
    );
  }
}

class _FlapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF0E4D4), _C.paper1],
      ).createShader(Rect.fromLTWH(0, 0, s.width, s.height));

    final border = Paint()
      ..color = _C.gold.withOpacity(0.60)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final shadow = Paint()
      ..color = Colors.black.withOpacity(0.08)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(s.width / 2, s.height)
      ..lineTo(s.width, 0)
      ..close();

    canvas.drawPath(path, shadow);
    canvas.drawPath(path, fill);
    canvas.drawPath(path, border);
  }

  @override
  bool shouldRepaint(_FlapPainter o) => false;
}

// ── Wax seal ──────────────────────────────────────────────────────────────────

class _WaxSeal extends StatelessWidget {
  final Animation<double> shimmerAnim;
  const _WaxSeal({required this.shimmerAnim});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: shimmerAnim,
      builder: (_, __) {
        final t = shimmerAnim.value;
        return Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              center: Alignment(-0.3 + 0.2 * t, -0.3 + 0.2 * t),
              colors: [
                Color.lerp(const Color(0xFFD4506A), const Color(0xFFE06888), t)!,
                const Color(0xFF7A1528),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF8B1A30).withOpacity(0.55),
                blurRadius: 14,
                spreadRadius: 1,
              ),
              BoxShadow(
                color: _C.gold.withOpacity(0.15 + 0.15 * t),
                blurRadius: 8,
                spreadRadius: 0,
              ),
            ],
            border: Border.all(
              color: _C.goldLight.withOpacity(0.35 + 0.25 * t),
              width: 1,
            ),
          ),
          child: const Center(
            child: Text(
              'خ',
              style: TextStyle(
                fontSize: 18,
                color: Colors.white,
                fontFamily: 'Georgia',
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// OPEN STATE
// ─────────────────────────────────────────────────────────────────────────────

class _OpenState extends StatelessWidget {
  final KhatRequest       request;
  final Animation<double> letterSlide;
  final Animation<double> letterFade;
  final Animation<double> letterScale;
  final Animation<double> buttonAnim;
  final VoidCallback      onAccept;
  final VoidCallback      onIgnore;

  const _OpenState({
    required this.request,
    required this.letterSlide,
    required this.letterFade,
    required this.letterScale,
    required this.buttonAnim,
    required this.onAccept,
    required this.onIgnore,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([letterSlide, letterFade, buttonAnim]),
      builder: (_, __) => Column(
        children: [
          Expanded(
            child: Transform.translate(
              offset: Offset(0, letterSlide.value),
              child: Transform.scale(
                scale: letterScale.value,
                child: Opacity(
                  opacity: letterFade.value,
                  child: _LetterCard(request: request),
                ),
              ),
            ),
          ),
          Transform.translate(
            offset: Offset(0, 44.0 * (1.0 - buttonAnim.value)),
            child: Opacity(
              opacity: buttonAnim.value,
              child: _ActionButtons(
                onAccept: onAccept,
                onIgnore: onIgnore,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// LETTER CARD  — warm paper aesthetic, NOT glassmorphism
// ─────────────────────────────────────────────────────────────────────────────

class _LetterCard extends StatelessWidget {
  final KhatRequest request;
  const _LetterCard({required this.request});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_C.paper0, _C.paper1],
            stops: [0.0, 1.0],
          ),
          boxShadow: [
            BoxShadow(
              color: _C.gold.withOpacity(0.20),
              blurRadius: 40,
              spreadRadius: 2,
            ),
            BoxShadow(
              color: Colors.black.withOpacity(0.38),
              blurRadius: 55,
              offset: const Offset(0, 16),
            ),
            // Top paper highlight
            BoxShadow(
              color: Colors.white.withOpacity(0.45),
              blurRadius: 0,
              spreadRadius: 0,
              offset: const Offset(0, -1),
            ),
          ],
          border: Border.all(
            color: _C.gold.withOpacity(0.45),
            width: 1.0,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            children: [
              // Subtle paper grain texture overlay
              Positioned.fill(child: _PaperTexture()),

              // Content
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Top: avatar + name + "wrote something for you" ──────────
                    _LetterHeader(request: request),

                    const SizedBox(height: 20),

                    // ── Gold rule ────────────────────────────────────────────────
                    _GoldRule(),

                    const SizedBox(height: 22),

                    // ── Salutation ───────────────────────────────────────────────
                    Text(
                      'Dear You,',
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 13.5,
                        fontStyle: FontStyle.italic,
                        color: _C.inkFaint,
                        letterSpacing: 0.3,
                      ),
                    ),

                    const SizedBox(height: 14),

                    // ── Letter body ──────────────────────────────────────────────
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Text(
                          request.message,
                          style: const TextStyle(
                            fontFamily: 'Georgia',
                            fontSize: 16,
                            height: 1.85,
                            color: _C.ink,
                            letterSpacing: 0.15,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // ── Sign-off + timestamp ─────────────────────────────────────
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // Timestamp
                        Text(
                          _timeAgo(request.sentAt),
                          style: TextStyle(
                            fontSize: 11,
                            color: _C.inkFaint.withOpacity(0.65),
                            letterSpacing: 0.3,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                        // Sign-off
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'With warmth,',
                              style: TextStyle(
                                fontFamily: 'Georgia',
                                fontSize: 11.5,
                                fontStyle: FontStyle.italic,
                                color: _C.inkFaint,
                                letterSpacing: 0.25,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              request.senderName,
                              style: const TextStyle(
                                fontFamily: 'Georgia',
                                fontSize: 14.5,
                                fontStyle: FontStyle.italic,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF9B3A5C),
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                      ],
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
}

// ─────────────────────────────────────────────────────────────────────────────
// PAPER TEXTURE  (pure paint — no external assets)
// ─────────────────────────────────────────────────────────────────────────────

class _PaperTexture extends StatelessWidget {
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _PaperTexturePainter(),
      );
}

class _PaperTexturePainter extends CustomPainter {
  static final _rng = math.Random(42);

  @override
  void paint(Canvas canvas, Size s) {
    final linePaint = Paint()
      ..color = _C.paperFold.withOpacity(0.07)
      ..strokeWidth = 0.5;

    // Faint ruled lines
    for (var i = 0; i < 30; i++) {
      final y = 28.0 + i * 22.0;
      if (y > s.height) break;
      canvas.drawLine(Offset(0, y), Offset(s.width, y), linePaint);
    }

    // Random specks (paper grain)
    final speckPaint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 120; i++) {
      final x = _rng.nextDouble() * s.width;
      final y = _rng.nextDouble() * s.height;
      final r = _rng.nextDouble() * 0.7;
      final a = _rng.nextDouble() * 0.06;
      speckPaint.color = Color.fromRGBO(160, 120, 80, a);
      canvas.drawCircle(Offset(x, y), r, speckPaint);
    }
  }

  @override
  bool shouldRepaint(_PaperTexturePainter o) => false;
}

// ─────────────────────────────────────────────────────────────────────────────
// LETTER HEADER  (inside paper card)
// ─────────────────────────────────────────────────────────────────────────────

class _LetterHeader extends StatelessWidget {
  final KhatRequest request;
  const _LetterHeader({required this.request});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Avatar — smaller on paper
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_C.roseMid, _C.lavender],
            ),
            boxShadow: [
              BoxShadow(
                color: _C.roseMid.withOpacity(0.30),
                blurRadius: 10,
                spreadRadius: 1,
              ),
            ],
            border: Border.all(
              color: _C.gold.withOpacity(0.55),
              width: 1.5,
            ),
          ),
          child: request.senderAvatarUrl != null
              ? ClipOval(
                  child: Image.network(
                    request.senderAvatarUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        _AvatarFallback(name: request.senderName),
                  ),
                )
              : _AvatarFallback(name: request.senderName, dark: true),
        ),

        const SizedBox(width: 13),

        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              request.senderName,
              style: const TextStyle(
                fontFamily: 'Georgia',
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: _C.ink,
                letterSpacing: 0.15,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${request.senderName} wrote something for you',
              style: TextStyle(
                fontSize: 11.5,
                color: _C.inkLight,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// AVATAR FALLBACK
// ─────────────────────────────────────────────────────────────────────────────

class _AvatarFallback extends StatelessWidget {
  final String name;
  final bool   dark;
  const _AvatarFallback({required this.name, this.dark = false});

  @override
  Widget build(BuildContext context) => Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: dark ? _C.ink : Colors.white,
          ),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// GOLD RULE  (inside paper card)
// ─────────────────────────────────────────────────────────────────────────────

class _GoldRule extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 0.7,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.transparent, _C.gold.withOpacity(0.55)],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9),
          child: Row(
            children: [
              Icon(Icons.diamond_outlined,
                  size: 7, color: _C.gold.withOpacity(0.70)),
              const SizedBox(width: 5),
              Icon(Icons.favorite_rounded,
                  size: 9, color: const Color(0xFFC05070).withOpacity(0.65)),
              const SizedBox(width: 5),
              Icon(Icons.diamond_outlined,
                  size: 7, color: _C.gold.withOpacity(0.70)),
            ],
          ),
        ),
        Expanded(
          child: Container(
            height: 0.7,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [_C.gold.withOpacity(0.55), Colors.transparent],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ORNAMENTAL RULE  (below envelope in sealed state)
// ─────────────────────────────────────────────────────────────────────────────

class _OrnamentalRule extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _FadeLine(rtl: true, width: 32),
        const SizedBox(width: 8),
        Icon(Icons.favorite_rounded,
            size: 7, color: _C.roseMid.withOpacity(0.55)),
        const SizedBox(width: 8),
        _FadeLine(rtl: false, width: 32),
      ],
    );
  }
}

class _FadeLine extends StatelessWidget {
  final bool  rtl;
  final double width;
  const _FadeLine({required this.rtl, required this.width});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: 0.7,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: rtl
                ? [Colors.transparent, Colors.white.withOpacity(0.22)]
                : [Colors.white.withOpacity(0.22), Colors.transparent],
          ),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// ACTION BUTTONS
// ─────────────────────────────────────────────────────────────────────────────

class _ActionButtons extends StatefulWidget {
  final VoidCallback onAccept;
  final VoidCallback onIgnore;
  const _ActionButtons({required this.onAccept, required this.onIgnore});

  @override
  State<_ActionButtons> createState() => _ActionButtonsState();
}

class _ActionButtonsState extends State<_ActionButtons> {
  bool _acceptDown = false;
  bool _ignoreDown = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Primary: Open Conversation ────────────────────────────────────────
          GestureDetector(
            onTapDown: (_) => setState(() => _acceptDown = true),
            onTapUp: (_) {
              setState(() => _acceptDown = false);
              widget.onAccept();
            },
            onTapCancel: () => setState(() => _acceptDown = false),
            child: AnimatedScale(
              scale: _acceptDown ? 0.97 : 1.0,
              duration: const Duration(milliseconds: 110),
              child: Container(
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFE8609A), Color(0xFFAA60D4)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFE8709A).withOpacity(0.50),
                      blurRadius: 24,
                      spreadRadius: 0,
                      offset: const Offset(0, 7),
                    ),
                    BoxShadow(
                      color: const Color(0xFFB070D4).withOpacity(0.25),
                      blurRadius: 40,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.favorite_rounded,
                      color: Colors.white,
                      size: 15,
                    ),
                    const SizedBox(width: 9),
                    const Text(
                      'Open Conversation',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 14),

          // ── Secondary: Ignore — text only, subordinate ────────────────────────
          GestureDetector(
            onTapDown: (_) => setState(() => _ignoreDown = true),
            onTapUp: (_) {
              setState(() => _ignoreDown = false);
              widget.onIgnore();
            },
            onTapCancel: () => setState(() => _ignoreDown = false),
            child: AnimatedScale(
              scale: _ignoreDown ? 0.97 : 1.0,
              duration: const Duration(milliseconds: 110),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 20),
                child: Text(
                  'Ignore',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Colors.white.withOpacity(0.42),
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}