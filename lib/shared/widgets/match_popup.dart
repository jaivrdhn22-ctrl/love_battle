import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../features/soulmate/services/soulmate_service.dart';

// ═════════════════════════════════════════════════════════════════════════════
//  ANIMATION TIMELINE (ms from initState)
//  ┌────────────────────────────────────────────────────────────────────────┐
//  │  0ms  │ _entryCtrl forward  (600ms, easeOutBack) — card bounces in    │
//  │  0ms  │ _sparkleCtrl repeat (3500ms cycle) — ambient sparkles begin   │
//  │ 100ms │ _contentCtrl forward (1350ms) — staggered reveals             │
//  │       │   0.00–0.38  title fade                                        │
//  │       │   0.10–0.52  photos fade + slight rise                        │
//  │       │   0.34–0.74  compat section fade + slide up                   │
//  │       │   0.60–1.00  subtitle + buttons fade + slide up               │
//  │ 360ms │ _burstCtrl forward (700ms, easeOut) — heart ring BURST +      │
//  │       │   background glow flash — the emotional "wow" peak            │
//  │1100ms │ _heartCtrl repeat (1000ms, reverse) — idle pulse begins       │
//  └────────────────────────────────────────────────────────────────────────┘
// ═════════════════════════════════════════════════════════════════════════════

// ─────────────────────────────────────────────────────────────────────────────
// PUBLIC ENTRY POINT — unchanged API, fully drop-in compatible
// ─────────────────────────────────────────────────────────────────────────────
class MatchPopup extends StatefulWidget {
  const MatchPopup({
    super.key,
    required this.currentUserPhoto,
    required this.matchedUserPhoto,
    required this.matchedUserName,
    required this.currentUserUid,
    required this.matchedUserUid,
    required this.onStartChat,
    required this.onContinueBrowsing,
  });

  final String currentUserPhoto;
  final String matchedUserPhoto;
  final String matchedUserName;
  final String currentUserUid;
  final String matchedUserUid;
  final VoidCallback onStartChat;
  final VoidCallback onContinueBrowsing;

  @override
  State<MatchPopup> createState() => _MatchPopupState();
}

class _MatchPopupState extends State<MatchPopup> with TickerProviderStateMixin {
  // ── 1. Dialog entry ───────────────────────────────────────────────────────
  late final AnimationController _entryCtrl;
  late final Animation<double> _entryAnim;

  // ── 2. One-shot heart burst ────────────────────────────────────────────────
  late final AnimationController _burstCtrl;
  late final Animation<double> _burstAnim;

  // ── 3. Idle heart pulse (begins after burst settles) ─────────────────────
  late final AnimationController _heartCtrl;
  late final Animation<double> _heartScale;
  late final Animation<double> _heartGlow;

  // ── 4. Staggered content reveals ──────────────────────────────────────────
  late final AnimationController _contentCtrl;
  late final Animation<double> _titleOpacity;
  late final Animation<double> _titleScale;
  late final Animation<double> _photosOpacity;
  late final Animation<Offset> _photosSlide;
  late final Animation<double> _compatOpacity;
  late final Animation<Offset> _compatSlide;
  late final Animation<double> _bottomOpacity;
  late final Animation<Offset> _bottomSlide;

  // ── 5. Premium sparkles ───────────────────────────────────────────────────
  late final AnimationController _sparkleCtrl;

  // ── Color tokens ──────────────────────────────────────────────────────────
  static const _roseDeep = Color(0xFFE8527A);
  static const _roseMid = Color(0xFFF472A0);
  static const _lavender = Color(0xFFB48EF7);

  static const _heartGradient = LinearGradient(
    colors: [Color(0xFFFF5FA2), Color(0xFFFF8AC8), Color(0xFFC7A6FF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const _titleGradient = LinearGradient(
    colors: [_roseDeep, _roseMid, _lavender],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
  static const _cardGradient = LinearGradient(
    colors: [Color(0xFF3A2751), Color(0xFF2A1A3D), Color(0xFF1E162B)],
    stops: [0.0, 0.58, 1.0],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
  static const _buttonGradient = LinearGradient(
    colors: [Color(0xFFE8527A), Color(0xFFBF3E8E)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  @override
  void initState() {
    super.initState();

    debugPrint('🖼️ MatchPopup currentUserPhoto: "${widget.currentUserPhoto}"');

    HapticFeedback.mediumImpact();

    // Entry — easeOutBack for the satisfying overshoot
    _entryCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _entryAnim = CurvedAnimation(parent: _entryCtrl, curve: Curves.easeOutBack);

    // Burst — one-shot, fast expand & fade
    _burstCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _burstAnim = CurvedAnimation(parent: _burstCtrl, curve: Curves.easeOut);

    // Heart idle pulse — starts after burst completes
    _heartCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _heartScale = Tween<double>(
      begin: 1.0,
      end: 1.31,
    ).animate(CurvedAnimation(parent: _heartCtrl, curve: Curves.easeInOutCubic));
    _heartGlow = Tween<double>(
      begin: 11.0,
      end: 27.0,
    ).animate(CurvedAnimation(parent: _heartCtrl, curve: Curves.easeInOutCubic));

    // Staggered content — overlapping intervals for continuous flow
    _contentCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    );
    _titleOpacity = _fade(0.00, 0.38);
    _titleScale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _contentCtrl,
        curve: const Interval(0.00, 0.42, curve: Curves.easeOutBack),
      ),
    );
    _photosOpacity = _fade(0.10, 0.52);
    _photosSlide = _slide(0.10, 0.52, const Offset(0, 0.12));
    _compatOpacity = _fade(0.34, 0.74);
    _compatSlide = _slide(0.34, 0.74, const Offset(0, 0.20));
    _bottomOpacity = _fade(0.60, 1.00);
    _bottomSlide = _slide(0.60, 1.00, const Offset(0, 0.24));

    // Premium sparkles — slow breathing cycle
    _sparkleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3500),
    )..repeat();

    // Orchestrated timeline
    _entryCtrl.forward();

    Future.delayed(const Duration(milliseconds: 100), () {
      if (!mounted) return;
      _contentCtrl.forward();
    });

    // Burst fires as photos near full opacity (~photo midpoint of reveal)
    Future.delayed(const Duration(milliseconds: 360), () {
      if (!mounted) return;
      HapticFeedback.lightImpact();
      _burstCtrl.forward();
    });

    // Idle pulse begins right as burst ring fully fades (360 + 700 + 40ms buffer)
    Future.delayed(const Duration(milliseconds: 1100), () {
      if (!mounted) return;
      _heartCtrl.repeat(reverse: true);
    });
  }

  Animation<double> _fade(double start, double end) =>
      Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
          parent: _contentCtrl,
          curve: Interval(start, end, curve: Curves.easeOutQuart),
        ),
      );

  Animation<Offset> _slide(double start, double end, Offset from) =>
      Tween<Offset>(begin: from, end: Offset.zero).animate(
        CurvedAnimation(
          parent: _contentCtrl,
          curve: Interval(start, end, curve: Curves.easeOutQuart),
        ),
      );

  @override
  void dispose() {
    _entryCtrl.dispose();
    _burstCtrl.dispose();
    _heartCtrl.dispose();
    _contentCtrl.dispose();
    _sparkleCtrl.dispose();
    super.dispose();
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      child: ScaleTransition(
        scale: _entryAnim,
        child: FadeTransition(
          opacity: CurvedAnimation(parent: _entryCtrl, curve: Curves.easeOut),
          child: _buildCard(),
        ),
      ),
    );
  }

  Widget _buildCard() {
    return Container(
      decoration: BoxDecoration(
        gradient: _cardGradient,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: _roseDeep.withValues(alpha: 34),
            blurRadius: 42,
            spreadRadius: -4,
            offset: const Offset(0, 18),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 52),
            blurRadius: 20,
            spreadRadius: -2,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: Stack(
          children: [
            Positioned.fill(child: _buildBackground()),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildTitle(),
                  const SizedBox(height: 30),
                  _buildPhotoRow(),
                  const SizedBox(height: 26),
                  _buildCompatibilitySection(),
                  const SizedBox(height: 18),
                  _buildSubtitle(),
                  const SizedBox(height: 30),
                  _buildButtons(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Background: glow flash + sparkles ─────────────────────────────────────
  Widget _buildBackground() {
    return Stack(
      children: [
        // Ambient romantic glow behind title area.
        Positioned(
          top: -96,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              width: 360,
              height: 220,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFF47CC8).withValues(alpha: 30),
                    const Color(0xFFC7A6FF).withValues(alpha: 14),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.46, 1.0],
                ),
              ),
            ),
          ),
        ),
        // Top radial glow — flashes on burst then settles back
        AnimatedBuilder(
          animation: _burstCtrl,
          builder: (_, __) {
            final flash = math.sin(_burstAnim.value * math.pi); // arc 0→1→0
            final extraW = flash * 116;
            final extraH = flash * 68;
            final extraAlpha = flash * 18;
            return Positioned(
              top: -70,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  width: 240 + extraW,
                  height: 160 + extraH,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: RadialGradient(
                      colors: [
                        _roseMid.withValues(alpha: 24.0 + extraAlpha),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        // Premium diamond sparkles
        AnimatedBuilder(
          animation: _sparkleCtrl,
          builder: (_, __) => CustomPaint(
            painter: _SparklePainter(_sparkleCtrl.value),
            size: Size.infinite,
          ),
        ),
        // Lift the lower section to avoid a heavy dark block.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: IgnorePointer(
            child: Container(
              height: 190,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    const Color(0xFFF4D7FF).withValues(alpha: 10),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── "It's a Match" ────────────────────────────────────────────────────────
  Widget _buildTitle() {
    return FadeTransition(
      opacity: _titleOpacity,
      child: ScaleTransition(
        scale: _titleScale,
        child: Column(
          children: [
            ShaderMask(
              shaderCallback: (b) => _titleGradient.createShader(b),
              blendMode: BlendMode.srcIn,
              child: Text(
                "It's a Match",
                style: GoogleFonts.sora(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.2,
                  height: 1.0,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'This one feels different  ✦',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 110),
                letterSpacing: 0.25,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Overlapping photos + burst heart ──────────────────────────────────────
  Widget _buildPhotoRow() {
    return FadeTransition(
      opacity: _photosOpacity,
      child: SlideTransition(
        position: _photosSlide,
        child: SizedBox(
          height: 122,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // Keep the heart burst in the visual center.
              Transform.translate(
                offset: const Offset(0, -8),
                child: _AnimatedHeart(
                  burstAnim: _burstAnim,
                  pulseScale: _heartScale,
                  pulseGlow: _heartGlow,
                  gradient: _heartGradient,
                  glowColor: _roseMid,
                ),
              ),
              // Photos are layered above burst/glow so they stay fully visible.
              Transform.translate(
                offset: const Offset(-46, 0),
                child: Transform.rotate(
                  angle: -6 * math.pi / 180,
                  child: _ProfilePhotoCircle(
                    photoUrl: widget.currentUserPhoto,
                    size: 92,
                    glowColor: _roseMid,
                    fallbackLabel: 'You',
                  ),
                ),
              ),
              Transform.translate(
                offset: const Offset(46, 0),
                child: Transform.rotate(
                  angle: 6 * math.pi / 180,
                  child: _ProfilePhotoCircle(
                    photoUrl: widget.matchedUserPhoto,
                    size: 92,
                    glowColor: _lavender,
                    fallbackLabel: widget.matchedUserName,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Compatibility — count-up + animated arc ───────────────────────────────
  Widget _buildCompatibilitySection() {
    return FadeTransition(
      opacity: _compatOpacity,
      child: SlideTransition(
        position: _compatSlide,
        child: FutureBuilder<int>(
          // Unchanged service call
          future: SoulmateService.getCompatibility(
            widget.currentUserUid,
            widget.matchedUserUid,
          ),
          builder: (context, snapshot) {
            final compatibility = snapshot.data ?? 72;
            return _CompatibilityWidget(
              key: ValueKey(compatibility),
              compatibility: compatibility,
            );
          },
        ),
      ),
    );
  }

  // ── Subtitle ──────────────────────────────────────────────────────────────
  Widget _buildSubtitle() {
    return FadeTransition(
      opacity: _bottomOpacity,
      child: SlideTransition(
        position: _bottomSlide,
        child: Text(
          '${widget.matchedUserName} felt it too. Say hello.',
          style: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: Colors.white.withValues(alpha: 150),
            height: 1.45,
            letterSpacing: 0.1,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  // ── Buttons ───────────────────────────────────────────────────────────────
  Widget _buildButtons() {
    return FadeTransition(
      opacity: _bottomOpacity,
      child: SlideTransition(
        position: _bottomSlide,
        child: Row(
          children: [
            Expanded(
              child: _GhostButton(
                label: 'Keep Browsing',
                onPressed: widget.onContinueBrowsing,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _GradientButton(
                label: 'Say Hello',
                gradient: _buttonGradient,
                glowColor: _roseDeep,
                onPressed: widget.onStartChat,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ANIMATED HEART — burst ring + idle pulse, clearly separated phases
// ─────────────────────────────────────────────────────────────────────────────
class _AnimatedHeart extends StatelessWidget {
  const _AnimatedHeart({
    required this.burstAnim,
    required this.pulseScale,
    required this.pulseGlow,
    required this.gradient,
    required this.glowColor,
  });

  final Animation<double> burstAnim;
  final Animation<double> pulseScale;
  final Animation<double> pulseGlow;
  final Gradient gradient;
  final Color glowColor;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([burstAnim, pulseScale, pulseGlow]),
      builder: (_, __) {
        final burst = burstAnim.value; // 0 → 1 one-shot

        // During burst: heart pops with sin arc then settles to 1.0.
        // After burst completes (value == 1.0), idle pulse takes over.
        final heartScale = burst < 1.0
            ? 1.0 + math.sin(burst * math.pi) * 0.34
            : pulseScale.value;
        final glowRadius = burst < 1.0
            ? math.sin(burst * math.pi) * 24.0
            : pulseGlow.value;

        return SizedBox(
          width: 106,
          height: 106,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Burst ring — visible only during one-shot phase
              if (burst > 0.0 && burst < 1.0)
                CustomPaint(
                  size: const Size(106, 106),
                  painter: _BurstRingPainter(t: burst, color: glowColor),
                ),
              // Heart
              Transform.scale(
                scale: heartScale,
                child: Container(
                  width: 63,
                  height: 63,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF1E1128),
                    boxShadow: [
                      BoxShadow(
                        color: glowColor.withValues(alpha: 214),
                        blurRadius: glowRadius,
                        spreadRadius: 2.2,
                      ),
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 64),
                        blurRadius: 10,
                        spreadRadius: -2,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: ShaderMask(
                    shaderCallback: (b) => gradient.createShader(b),
                    blendMode: BlendMode.srcIn,
                    child: const Icon(
                      Icons.favorite_rounded,
                      size: 37,
                      color: Colors.white,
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

// ─────────────────────────────────────────────────────────────────────────────
// BURST RING PAINTER — expanding + fading ring, the "wow" peak moment
// ─────────────────────────────────────────────────────────────────────────────
class _BurstRingPainter extends CustomPainter {
  const _BurstRingPainter({required this.t, required this.color});
  final double t; // 0 → 1 (already easeOut curved from parent)
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    // Ring expands from r=14 → r=52; simultaneously fades and thins
    final radius = 14.0 + (52.0 - 14.0) * t;
    final opacity = (1.0 - t) * 0.65;
    final strokeWidth = (3.5 - 3.0 * t).clamp(0.1, 3.5);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withValues(alpha: opacity * 255.0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );
  }

  @override
  bool shouldRepaint(_BurstRingPainter old) => old.t != t;
}

// ─────────────────────────────────────────────────────────────────────────────
// COMPATIBILITY WIDGET — count-up number + animated arc progress in sync
// ─────────────────────────────────────────────────────────────────────────────
class _CompatibilityWidget extends StatefulWidget {
  const _CompatibilityWidget({super.key, required this.compatibility});
  final int compatibility;

  @override
  State<_CompatibilityWidget> createState() => _CompatibilityWidgetState();
}

class _CompatibilityWidgetState extends State<_CompatibilityWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _progressAnim; // 0.0 → (target/100), drives arc
  late final Animation<int> _countAnim; // 0 → target, drives display number

  static const _roseDeep = Color(0xFFE8527A);
  static const _roseMid = Color(0xFFF472A0);
  static const _lavender = Color(0xFFB48EF7);

  String get _label {
    final v = widget.compatibility;
    if (v >= 95) return 'Written in the stars  🌟';
    if (v >= 90) return 'A rare connection  ✨';
    if (v >= 80) return 'Deeply compatible  💫';
    if (v >= 70) return 'A real spark  ⚡';
    return 'Good energy  💛';
  }

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
    final curve = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _progressAnim = Tween<double>(
      begin: 0.0,
      end: widget.compatibility / 100.0,
    ).animate(curve);
    _countAnim = IntTween(begin: 0, end: widget.compatibility).animate(curve);

    // Delay so section's slide-in plays first, then count-up draws attention
    Future.delayed(const Duration(milliseconds: 80), () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Arc + count-up number — both driven by same animation
            SizedBox(
              width: 148,
              height: 84,
              child: CustomPaint(
                painter: _ArcProgressPainter(
                  progress: _progressAnim.value,
                  trackColor: Colors.white.withValues(alpha: 18),
                  gradient: const SweepGradient(
                    startAngle: math.pi,
                    endAngle: 2 * math.pi,
                    colors: [_roseDeep, _roseMid, _lavender],
                  ),
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: ShaderMask(
                      shaderCallback: (b) => const LinearGradient(
                        colors: [_roseDeep, _lavender],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ).createShader(b),
                      blendMode: BlendMode.srcIn,
                      child: Text(
                        '${_countAnim.value}%',
                        style: GoogleFonts.sora(
                          fontSize: 38,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.4,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            // Label pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: LinearGradient(
                  colors: [
                    _roseDeep.withValues(alpha: 38),
                    _lavender.withValues(alpha: 38),
                  ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 18),
                  width: 1,
                ),
              ),
              child: Text(
                _label,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: 0.25,
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'COMPATIBILITY',
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 65),
                letterSpacing: 1.6,
              ),
            ),
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ARC PROGRESS PAINTER — animated via _progressAnim (0 → target/100)
// ─────────────────────────────────────────────────────────────────────────────
class _ArcProgressPainter extends CustomPainter {
  const _ArcProgressPainter({
    required this.progress,
    required this.trackColor,
    required this.gradient,
  });
  final double progress;
  final Color trackColor;
  final SweepGradient gradient;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height - 4;
    final radius = math.min(cx, cy) - 9;
    const strokeW = 8.0;
    const startAngle = math.pi;
    const sweepAngle = math.pi;

    // Track
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: radius),
      startAngle,
      sweepAngle,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round,
    );

    // Progress fill
    if (progress > 0.005) {
      final arcRect = Rect.fromCircle(center: Offset(cx, cy), radius: radius);
      canvas.drawArc(
        arcRect,
        startAngle,
        sweepAngle * progress,
        false,
        Paint()
          ..shader = gradient.createShader(arcRect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_ArcProgressPainter old) => old.progress != progress;
}

// ─────────────────────────────────────────────────────────────────────────────
// PROFILE PHOTO CIRCLE
// ─────────────────────────────────────────────────────────────────────────────
class _ProfilePhotoCircle extends StatelessWidget {
  const _ProfilePhotoCircle({
    required this.photoUrl,
    required this.size,
    required this.glowColor,
    required this.fallbackLabel,
  });
  final String photoUrl;
  final double size;
  final Color glowColor;
  final String fallbackLabel;

  @override
  Widget build(BuildContext context) {
    final normalizedUrl = photoUrl.trim();
    final parsedUri = Uri.tryParse(normalizedUrl);
    final hasValidPhotoUrl =
        normalizedUrl.isNotEmpty &&
        parsedUri != null &&
        (parsedUri.scheme == 'http' || parsedUri.scheme == 'https') &&
        parsedUri.host.isNotEmpty;

    return Center(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 110),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: glowColor.withValues(alpha: 50),
              blurRadius: 20,
              spreadRadius: -2,
            ),
          ],
        ),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: glowColor.withValues(alpha: 170),
              width: 2.5,
            ),
          ),
          child: ClipOval(
            child: hasValidPhotoUrl
                ? Image.network(
                    normalizedUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _placeholder(),
                  )
                : _placeholder(),
          ),
        ),
      ),
    );
  }

  Widget _placeholder() {
    final initial = fallbackLabel.trim().isNotEmpty
        ? fallbackLabel.trim().characters.first.toUpperCase()
        : '?';
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFBC4B87), Color(0xFF7B4CC9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          fontSize: size * 0.38,
          fontWeight: FontWeight.w800,
          color: Colors.white.withValues(alpha: 230),
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// GRADIENT FILL BUTTON — shimmer sweep + deeper layered shadow
// ─────────────────────────────────────────────────────────────────────────────
class _GradientButton extends StatefulWidget {
  const _GradientButton({
    required this.label,
    required this.gradient,
    required this.glowColor,
    required this.onPressed,
  });
  final String label;
  final Gradient gradient;
  final Color glowColor;
  final VoidCallback onPressed;

  @override
  State<_GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<_GradientButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerCtrl;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    // Shimmer sweeps once per 2.6s — alive without being distracting
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void dispose() {
    _shimmerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        HapticFeedback.lightImpact();
        widget.onPressed();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            // Two-layer shadow: wide ambient glow + tight key light = depth
            boxShadow: _pressed
                ? []
                : [
                    BoxShadow(
                      color: widget.glowColor.withValues(alpha: 30),
                      blurRadius: 18,
                      spreadRadius: -2,
                      offset: const Offset(0, 6),
                    ),
                    BoxShadow(
                      color: widget.glowColor.withValues(alpha: 50),
                      blurRadius: 6,
                      spreadRadius: -4,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Base gradient
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(gradient: widget.gradient),
                  ),
                ),
                // Shimmer light sweep
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _shimmerCtrl,
                    builder: (_, __) => CustomPaint(
                      painter: _ShimmerPainter(_shimmerCtrl.value),
                    ),
                  ),
                ),
                // Label — on top
                Text(
                  widget.label,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: 0.3,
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

// ─────────────────────────────────────────────────────────────────────────────
// SHIMMER SWEEP PAINTER — diagonal light crossing button periodically
// ─────────────────────────────────────────────────────────────────────────────
class _ShimmerPainter extends CustomPainter {
  const _ShimmerPainter(this.t);
  final double t; // 0 → 1, looping

  @override
  void paint(Canvas canvas, Size size) {
    // Sweep visible in first 38% of cycle, then pauses. Feels natural.
    final rawProgress = (t / 0.38).clamp(0.0, 1.0);
    if (rawProgress >= 1.0) return;

    final sweepT = Curves.easeInOut.transform(rawProgress);
    // Stripe center moves from (-barHalf) → (width + barHalf)
    const barHalf = 44.0;
    final cx = -barHalf + (size.width + barHalf * 2) * sweepT;

    final left = (cx - barHalf) / size.width;
    final right = (cx + barHalf) / size.width;

    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            Colors.white.withOpacity(0.14),
            Colors.white.withOpacity(0.10),
            Colors.transparent,
          ],
          stops: const [0.0, 0.40, 0.60, 1.0],
          begin: Alignment(left * 2 - 1, -0.5),
          end: Alignment(right * 2 - 1, 0.5),
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_ShimmerPainter old) => old.t != t;
}

// ─────────────────────────────────────────────────────────────────────────────
// GHOST OUTLINE BUTTON — soft secondary, press scale + opacity
// ─────────────────────────────────────────────────────────────────────────────
class _GhostButton extends StatefulWidget {
  const _GhostButton({required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;

  @override
  State<_GhostButton> createState() => _GhostButtonState();
}

class _GhostButtonState extends State<_GhostButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        HapticFeedback.selectionClick();
        widget.onPressed();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: AnimatedOpacity(
          opacity: _pressed ? 0.55 : 1.0,
          duration: const Duration(milliseconds: 110),
          child: Container(
            height: 52,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: LinearGradient(
                colors: [
                  Colors.white.withValues(alpha: 12),
                  const Color(0xFFE8527A).withValues(alpha: 16),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 38),
                width: 1.5,
              ),
              boxShadow: _pressed
                  ? []
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 35),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
            ),
            alignment: Alignment.center,
            child: Text(
              widget.label,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 175),
                letterSpacing: 0.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SPARKLE PAINTER
// 8 particles — 4-pointed diamond star shape, intentional placement,
// varied rose / lavender / white colors, slow 3500ms breathing cycle.
// Each particle drifts in brightness independently via phase offset.
// ─────────────────────────────────────────────────────────────────────────────
class _SparklePainter extends CustomPainter {
  const _SparklePainter(this.t);
  final double t;

  // Intentionally placed to feel balanced, not randomly scattered
  static const List<_SparkleSpec> _specs = [
    _SparkleSpec(
      x: 0.07,
      y: 0.05,
      phase: 0.00,
      size: 4.5,
      color: Color(0xFFFFEEF4),
    ),
    _SparkleSpec(
      x: 0.90,
      y: 0.09,
      phase: 0.38,
      size: 3.5,
      color: Color(0xFFB48EF7),
    ),
    _SparkleSpec(
      x: 0.14,
      y: 0.40,
      phase: 0.65,
      size: 3.0,
      color: Color(0xFFF472A0),
    ),
    _SparkleSpec(
      x: 0.84,
      y: 0.33,
      phase: 0.17,
      size: 5.0,
      color: Color(0xFFFFFFFF),
    ),
    _SparkleSpec(
      x: 0.50,
      y: 0.03,
      phase: 0.82,
      size: 2.8,
      color: Color(0xFFB48EF7),
    ),
    _SparkleSpec(
      x: 0.73,
      y: 0.60,
      phase: 0.48,
      size: 3.5,
      color: Color(0xFFFFEEF4),
    ),
    _SparkleSpec(
      x: 0.20,
      y: 0.68,
      phase: 0.27,
      size: 4.0,
      color: Color(0xFFF472A0),
    ),
    _SparkleSpec(
      x: 0.62,
      y: 0.20,
      phase: 0.73,
      size: 3.2,
      color: Color(0xFFFFFFFF),
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    for (final s in _specs) {
      final phase = (t + s.phase) % 1.0;
      final brightness = math.sin(phase * math.pi); // 0 → 1 → 0 per cycle
      final opacity = (brightness * 190).clamp(0.0, 255.0).toInt();
      if (opacity < 8) continue;

      // Size breathes slightly with brightness
      final radius = s.size * (0.7 + 0.3 * brightness);

      // Compose colour with animated alpha
      paint.color = Color((s.color.value & 0x00FFFFFF) | (opacity << 24));

      _drawDiamondStar(
        canvas,
        Offset(s.x * size.width, s.y * size.height),
        radius,
        paint,
      );
    }
  }

  /// 4-pointed diamond star — the premium "glint" sparkle shape
  void _drawDiamondStar(Canvas canvas, Offset center, double r, Paint paint) {
    const inner = 0.28; // inner point ratio relative to outer
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r * inner, center.dy - r * inner)
      ..lineTo(center.dx + r, center.dy)
      ..lineTo(center.dx + r * inner, center.dy + r * inner)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r * inner, center.dy + r * inner)
      ..lineTo(center.dx - r, center.dy)
      ..lineTo(center.dx - r * inner, center.dy - r * inner)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.t != t;
}

class _SparkleSpec {
  const _SparkleSpec({
    required this.x,
    required this.y,
    required this.phase,
    required this.size,
    required this.color,
  });
  final double x;
  final double y;
  final double phase;
  final double size;
  final Color color;
}
