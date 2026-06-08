import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

enum _ComposePhase { sealed, opening, writing, sending }

class _K {
  static const rose      = Color(0xFFE8709A);
  static const roseMid   = Color(0xFFE88FB4);
  static const lavender  = Color(0xFFB06ED4);
  static const gold      = Color(0xFFD4AF6A);
  static const goldLight = Color(0xFFE8CC8A);
  static const paper0    = Color(0xFFF8F1E7);
  static const paper1    = Color(0xFFF4ECE1);
  static const paperFold = Color(0xFFCCAA80);
  static const wax0      = Color(0xFFD4506A);
  static const wax1      = Color(0xFFE06888);
  static const wax2      = Color(0xFF7A1528);
  static const waxShadow = Color(0xFF8B1A30);
  
  // 🖋️ Classic Indian Royal Blue Ink color
  static const classicBlueInk = Color(0xFF1A4593); 
}

class KhatComposeScreen extends StatefulWidget {
  const KhatComposeScreen({
    super.key,
    required this.recipientName,
    this.recipientPhotoUrl,
    this.senderName = 'You',
    this.embedInModal = false,
  });

  final String  recipientName;
  final String? recipientPhotoUrl;
  final String  senderName;
  final bool    embedInModal;

  @override
  State<KhatComposeScreen> createState() => _KhatComposeScreenState();
}

class _KhatComposeScreenState extends State<KhatComposeScreen> with TickerProviderStateMixin {
  static const int _charLimit = 150;
  _ComposePhase _phase = _ComposePhase.sealed;

  final TextEditingController _ctrl  = TextEditingController();
  final FocusNode             _focus = FocusNode();
  int _charCount = 0;

  late final AnimationController _envLifecycleCtrl;
  late final AnimationController _sendCtrl; // Dedicated controller for seamless flight sequence
  late final AnimationController _shimmerCtrl;

  late final Animation<double> _flapOpenAnim;
  late final Animation<double> _sealFadeAnim;
  late final Animation<double> _paperRiseAnim;
  late final Animation<double> _paperFadeAnim;
  
  // Send flight animations
  late final Animation<Offset> _envelopeFlyAnim;
  late final Animation<double> _envelopeFadeAnim;
  late final Animation<double> _particleBurstAnim;

  @override
  void initState() {
    super.initState();

    _envLifecycleCtrl = AnimationController(
      vsync: this, 
      duration: const Duration(milliseconds: 2200),
    );

    // Dedicated send controller for total sequential control
    _sendCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    // Forward Open Sequence Config
    _sealFadeAnim = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _envLifecycleCtrl, curve: const Interval(0.0, 0.15, curve: Curves.easeOut)),
    );
    _flapOpenAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _envLifecycleCtrl, curve: const Interval(0.15, 0.45, curve: Curves.easeInOutCubic)),
    );
    _paperRiseAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _envLifecycleCtrl, curve: const Interval(0.45, 0.85, curve: Curves.fastOutSlowIn)),
    );
    _paperFadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _envLifecycleCtrl, curve: const Interval(0.45, 0.65, curve: Curves.easeOut)),
    );

    // Pure Flight & Fade Sequence - Initialized exactly once now!
    _envelopeFlyAnim = Tween<Offset>(begin: Offset.zero, end: const Offset(0.0, -2.5)).animate(
      CurvedAnimation(parent: _sendCtrl, curve: Curves.easeInCubic),
    );
    _envelopeFadeAnim = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _sendCtrl, curve: const Interval(0.2, 1.0, curve: Curves.easeIn)),
    );
    _particleBurstAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _sendCtrl, curve: const Interval(0.0, 0.4, curve: Curves.easeOut)),
    );

    _shimmerCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _ctrl.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final n = _ctrl.text.length;
    if (n != _charCount) setState(() => _charCount = n);
  }

  Future<void> _openEnvelope() async {
    if (_phase != _ComposePhase.sealed) return;
    HapticFeedback.mediumImpact();
    setState(() => _phase = _ComposePhase.opening);

    await _envLifecycleCtrl.forward();
    
    if (mounted) {
      setState(() => _phase = _ComposePhase.writing);
      HapticFeedback.selectionClick();
      
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_focus.canRequestFocus) {
          _focus.requestFocus();
        }
      });
    }
  }

  bool get _canSend =>
      _phase == _ComposePhase.writing &&
      _ctrl.text.trim().isNotEmpty &&
      _charCount <= _charLimit;

  Future<void> _handleSend() async {
    if (!_canSend) return;
    HapticFeedback.mediumImpact();
    _focus.unfocus();
    
    await Future.delayed(const Duration(milliseconds: 200));
    
    setState(() => _phase = _ComposePhase.sending);
    
    // Snappy closing timing adjustment
    _envLifecycleCtrl.duration = const Duration(milliseconds: 1200);
    
    // STEP 1: Exact opposite sequence (Letter sinks completely, then the triangle flap flips closed)
    await _envLifecycleCtrl.reverse();
    
    // STEP 2: Envelope smoothly flies away up off the screen with a particle burst
    await _sendCtrl.forward();
    
    if (mounted) {
      Navigator.of(context).pop(_ctrl.text.trim());
    }
  }

  @override
  void dispose() {
    _envLifecycleCtrl.dispose();
    _sendCtrl.dispose();
    _shimmerCtrl.dispose();
    _focus.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const double envW = 320.0;
    const double envH = 210.0;
    const double flapH = 100.0;
    
    return PopScope(
      canPop: _phase != _ComposePhase.sending,
      child: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            left: 24, 
            right: 24, 
            top: 60, 
            bottom: MediaQuery.of(context).viewInsets.bottom > 0 ? 8 : 32,
          ),
          child: AnimatedBuilder(
            animation: Listenable.merge([_envLifecycleCtrl, _sendCtrl]),
            builder: (context, child) {
              final double currentRiseFactor = _paperRiseAnim.value;
              final double currentFlapFactor = _flapOpenAnim.value;
              final double currentSealOpacity = _sealFadeAnim.value;
              
              final double paperOffsetY = - (envH * 0.70) * currentRiseFactor;
              final double currentPaperVisibility = _paperFadeAnim.value;

              return SlideTransition(
                position: _envelopeFlyAnim,
                child: FadeTransition(
                  opacity: _envelopeFadeAnim,
                  child: Container(
                    width: envW,
                    height: envH + flapH + (envH * 0.70),
                    alignment: Alignment.bottomCenter,
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      clipBehavior: Clip.none,
                      children: [
                        
                        // LAYER 1: Envelope Deep Pocket Base Background
                        _EnvelopeBaseContainer(width: envW, height: envH),

                        // LAYER 2: Articulating Closing Top Flap
                        Positioned(
                          bottom: envH - 2,
                          child: _EnvelopeArticulatedFlap(
                            width: envW,
                            flapH: flapH,
                            progress: currentFlapFactor,
                          ),
                        ),

                        // LAYER 3: Luxury Paper Page Document
                        Positioned(
                          bottom: 0,
                          child: Transform.translate(
                            offset: Offset(0, paperOffsetY),
                            child: Opacity(
                              opacity: currentPaperVisibility,
                              child: SizedBox(
                                width: envW - 12,
                                height: envH + (envH * 0.65),
                                child: _LuxuryPaper(
                                  recipientName: widget.recipientName,
                                  senderName: widget.senderName,
                                  ctrl: _ctrl,
                                  focus: _focus,
                                  charCount: _charCount,
                                  charLimit: _charLimit,
                                  enabled: _phase == _ComposePhase.writing,
                                ),
                              ),
                            ),
                          ),
                        ),

                        // LAYER 4: Foreground Pocket Overlap
                        _EnvelopeFrontPocketOverlay(width: envW, height: envH),

                        // LAYER 4.5: Fixed Send Button on Bottom Part of Envelope
                        if (_phase == _ComposePhase.writing)
                          Positioned(
                            bottom: 16,
                            right: 16,
                            child: _MiniSendActionRow(
                              enabled: _canSend,
                              onPressed: _handleSend,
                            ),
                          ),

                        // LAYER 5: Wax Seal Stamp Trigger Base
                        Positioned(
                          bottom: envH * 0.5 - 24,
                          child: Opacity(
                            opacity: currentSealOpacity.clamp(0.0, 1.0),
                            child: GestureDetector(
                              onTap: _openEnvelope,
                              child: _WaxSeal(shimmer: _shimmerCtrl.view),
                            ),
                          ),
                        ),

                        // LAYER 6: Spark Burst Particle FX overlay
                        if (_phase == _ComposePhase.sending && _particleBurstAnim.value > 0)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: _GoldenParticleBurst(progress: _particleBurstAnim.value),
                            ),
                          ),

                        // LAYER 7: RECIPIENT HEADER
                        if (_phase == _ComposePhase.sealed || _phase == _ComposePhase.opening)
                          Positioned(
                            bottom: envH + 12, 
                            left: 0,
                            right: 0,
                            child: Opacity(
                              opacity: _sealFadeAnim.value.clamp(0.0, 1.0),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(color: _K.goldLight.withValues(alpha: 0.6), width: 2),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.25),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        )
                                      ]
                                    ),
                                    child: CircleAvatar(
                                      radius: 35,
                                      backgroundColor: _K.goldLight.withValues(alpha: 0.15),
                                      foregroundImage: widget.recipientPhotoUrl != null
                                          ? NetworkImage(widget.recipientPhotoUrl!)
                                          : null,
                                      child: Text(
                                        widget.recipientName.isNotEmpty ? widget.recipientName[0].toUpperCase() : '?',
                                        style: GoogleFonts.cinzel(
                                          fontSize: 24,
                                          fontWeight: FontWeight.bold,
                                          color: _K.goldLight,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Tap to send khat to',
                                    style: GoogleFonts.playfairDisplay(
                                      fontSize: 15,
                                      color: Colors.white60,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.recipientName,
                                    style: GoogleFonts.cinzel(
                                      fontSize: 21,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                ],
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
    );
  }
}

class _EnvelopeBaseContainer extends StatelessWidget {
  final double width, height;
  const _EnvelopeBaseContainer({required this.width, required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
        color: Color.lerp(const Color(0xFFF4ECE1), const Color(0xFFDCC8B0), 0.3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
    );
  }
}

class _EnvelopeFrontPocketOverlay extends StatelessWidget {
  final double width, height;
  const _EnvelopeFrontPocketOverlay({required this.width, required this.height});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: width,
        height: height,
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(8)),
          color: Colors.transparent,
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
          child: CustomPaint(
            size: Size(width, height),
            painter: _EnvelopePocketStructuralPainter(),
          ),
        ),
      ),
    );
  }
}

class _EnvelopePocketStructuralPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final fillPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [_K.paper0, _K.paper1],
      ).createShader(Rect.fromLTWH(0, 0, s.width, s.height));

    final borderPaint = Paint()
      ..color = _K.gold.withValues(alpha: 0.45)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.15)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    final pocketPath = Path()
      ..moveTo(0, 0)
      ..lineTo(s.width * 0.5, s.height * 0.55)
      ..lineTo(s.width, 0)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();

    canvas.drawPath(pocketPath, shadowPaint);
    canvas.drawPath(pocketPath, fillPaint);
    canvas.drawPath(pocketPath, borderPaint);

    final accentPaint = Paint()
      ..color = _K.paperFold.withValues(alpha: 0.35)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    canvas.drawLine(Offset(0, s.height), Offset(s.width * 0.5, s.height * 0.55), accentPaint);
    canvas.drawLine(Offset(s.width, s.height), Offset(s.width * 0.5, s.height * 0.55), accentPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _EnvelopeArticulatedFlap extends StatelessWidget {
  final double width, flapH, progress;
  const _EnvelopeArticulatedFlap({
    required this.width, required this.flapH, required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Transform(
      alignment: Alignment.bottomCenter,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0x0002 / 2.5) 
        ..rotateX(-math.pi * (1.0 - progress)), 
      child: CustomPaint(
        size: Size(width, flapH),
        painter: _FlapStructuralPainter(),
      ),
    );
  }
}

class _FlapStructuralPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0xFFF2E6D6), _K.paper1],
      ).createShader(Rect.fromLTWH(0, 0, s.width, s.height));

    final border = Paint()
      ..color = _K.gold.withValues(alpha: 0.50)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(0, s.height)
      ..lineTo(s.width / 2, 0)
      ..lineTo(s.width, s.height)
      ..close();

    canvas.drawPath(path, fill);
    canvas.drawPath(path, border);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LuxuryPaper extends StatelessWidget {
  final String                recipientName;
  final String                senderName;
  final TextEditingController ctrl;
  final FocusNode             focus;
  final int                   charCount;
  final int                   charLimit;
  final bool                  enabled;

  const _LuxuryPaper({
    required this.recipientName,
    required this.senderName,
    required this.ctrl,
    required this.focus,
    required this.charCount,
    required this.charLimit,
    required this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipPath(
        clipper: _TornPaperClipper(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const _PaperTextureSurface(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 90),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Dear $recipientName,',
                    style: GoogleFonts.caveat(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: _K.classicBlueInk,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: _StationeryTextField(
                      ctrl: ctrl,
                      focus: focus,
                      enabled: enabled,
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('With warmth,', style: GoogleFonts.caveat(fontSize: 18, color: _K.classicBlueInk.withValues(alpha: 0.7))),
                          Text(senderName, style: GoogleFonts.caveat(fontSize: 26, fontWeight: FontWeight.bold, color: _K.classicBlueInk)),
                        ],
                      ),
                      _StationeryCounter(count: charCount, limit: charLimit),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StationeryTextField extends StatelessWidget {
  final TextEditingController ctrl;
  final FocusNode             focus;
  final bool                  enabled;

  const _StationeryTextField({required this.ctrl, required this.focus, required this.enabled});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: ctrl,
      focusNode: focus,
      enabled: enabled,
      maxLength: 150,
      maxLines: null,
      keyboardType: TextInputType.multiline,
      textCapitalization: TextCapitalization.sentences,
      cursorColor: _K.classicBlueInk,
      style: GoogleFonts.caveat(
        fontSize: 24,
        height: 1.2,
        color: _K.classicBlueInk,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        hintText: 'Pour your heart onto the page…',
        filled: false, 
        fillColor: Colors.transparent,
        hintStyle: GoogleFonts.caveat(
          fontSize: 24,
          color: _K.classicBlueInk.withValues(alpha: 0.35),
        ),
        border: InputBorder.none,
        focusedBorder: InputBorder.none,
        enabledBorder: InputBorder.none,
        counterText: '',
        isDense: true,
        contentPadding: EdgeInsets.zero,
      ),
    );
  }
}

class _MiniSendActionRow extends StatelessWidget {
  final bool enabled;
  final VoidCallback onPressed;
  const _MiniSendActionRow({required this.enabled, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: IconButton.filled(
        onPressed: enabled ? onPressed : null,
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xFFE8609A),
          disabledBackgroundColor: Colors.grey.withValues(alpha: 0.3),
        ),
        icon: const Icon(Icons.send_rounded, size: 16, color: Colors.white),
      ),
    );
  }
}

class _StationeryCounter extends StatelessWidget {
  final int count;
  final int limit;
  const _StationeryCounter({required this.count, required this.limit});

  @override
  Widget build(BuildContext context) {
    return Text(
      '$count / $limit',
      style: TextStyle(fontFamily: 'Georgia', fontSize: 11, fontStyle: FontStyle.italic, color: _K.classicBlueInk.withValues(alpha: 0.6)),
    );
  }
}

class _PaperTextureSurface extends CustomPainterWidget {
  const _PaperTextureSurface();
  @override
  CustomPainter buildPainter() => _PaperTexturePainter();
}

abstract class CustomPainterWidget extends StatelessWidget {
  const CustomPainterWidget({super.key});
  CustomPainter buildPainter();
  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(painter: buildPainter()));
}

class _PaperTexturePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final rect = Offset.zero & s;
    final paperPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [Color(0xFFFAF4E8), Color(0xFFF3E8D4), Color(0xFFEADCC3)],
      ).createShader(rect);
    canvas.drawRect(rect, paperPaint);

    final burnPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center, radius: 0.9,
        colors: [Colors.transparent, const Color(0x085C4030), const Color(0x603A2010)],
        stops: const [0.6, 0.85, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, burnPaint);
  }
  @override
  bool shouldRepaint(_PaperTexturePainter o) => false;
}

class _TornPaperClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    final random = math.Random(101);
    void drawTornEdge(Offset start, Offset end, int segments) {
      final dx = (end.dx - start.dx) / segments;
      final dy = (end.dy - start.dy) / segments;
      for (int i = 1; i <= segments; i++) {
        final targetX = start.dx + (dx * i);
        final targetY = start.dy + (dy * i);
        double deviation = (random.nextDouble() - 0.5) * 1.8;
        if (dx == 0) {
          path.lineTo(targetX + deviation, targetY);
        } else {
          path.lineTo(targetX, targetY + deviation);
        }
      }
    }
    path.moveTo(1, 1);
    drawTornEdge(const Offset(1, 1), Offset(size.width - 1, 1), 50);
    drawTornEdge(Offset(size.width - 1, 1), Offset(size.width - 1, size.height - 1), 60);
    drawTornEdge(Offset(size.width - 1, size.height - 1), Offset(1, size.height - 1), 50);
    drawTornEdge(Offset(1, size.height - 1), const Offset(1, 1), 60);
    path.close();
    return path;
  }
  @override
  bool shouldReclip(_TornPaperClipper oldClipper) => false;
}

class _WaxSeal extends StatelessWidget {
  final Animation<double> shimmer;
  const _WaxSeal({required this.shimmer});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: shimmer,
      builder: (_, __) {
        final t = shimmer.value;
        return Container(
          width: 48, height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              center: Alignment(-0.2 + 0.1 * t, -0.2 + 0.1 * t),
              colors: [Color.lerp(_K.wax0, _K.wax1, t)!, _K.wax2],
            ),
            boxShadow: [
              BoxShadow(color: _K.waxShadow.withValues(alpha: 0.6), blurRadius: 10, spreadRadius: 1),
            ],
            border: Border.all(color: _K.goldLight.withValues(alpha: 0.4), width: 1),
          ),
          child: const Center(
            child: Text('خ', style: TextStyle(fontSize: 20, color: Colors.white, fontFamily: 'Georgia', fontWeight: FontWeight.bold)),
          ),
        );
      },
    );
  }
}

class _GoldenParticleBurst extends StatelessWidget {
  final double progress;
  const _GoldenParticleBurst({required this.progress});

  static final _particles = List.generate(12, (i) {
    final rng = math.Random(i * 5 + 2);
    return (
      angle: (i / 12) * 2 * math.pi + rng.nextDouble() * 0.3,
      dist: 30.0 + rng.nextDouble() * 25,
      size: 2.0 + rng.nextDouble() * 2,
    );
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ParticlePainter(progress: progress, particles: _particles),
    );
  }
}

class _ParticlePainter extends CustomPainter {
  final double progress;
  final List<({double angle, double dist, double size})> particles;
  _ParticlePainter({required this.progress, required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final t = Curves.easeOut.transform(progress);
    final fade = (1 - progress);
    final paint = Paint()..color = _K.goldLight.withValues(alpha: fade);

    for (final p in particles) {
      canvas.drawCircle(
        Offset(cx + math.cos(p.angle) * p.dist * t, cy + math.sin(p.angle) * p.dist * t),
        p.size,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter old) => old.progress != progress;
}