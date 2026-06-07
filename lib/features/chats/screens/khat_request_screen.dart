import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// ─────────────────────────────────────────────────────────────────────────────
// DATA MODEL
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
// SCREEN PHASE STATE MACHINE
// ─────────────────────────────────────────────────────────────────────────────

enum _RequestPhase { sealed, opening, open }

// ─────────────────────────────────────────────────────────────────────────────
// PALETTE
// ─────────────────────────────────────────────────────────────────────────────

class _K {
  static const bg0       = Color(0xFF130818);
  static const bg1       = Color(0xFF1E0B2C);
  static const bg2       = Color(0xFF260E38);
  static const rose      = Color(0xFFE8709A);
  static const roseMid   = Color(0xFFE88FB4);
  static const lavender  = Color(0xFFB06ED4);
  static const gold      = Color(0xFFD4AF6A);
  static const goldLight = Color(0xFFE8CC8A);
  static const paper0    = Color(0xFFF8F1E7);
  static const paper1    = Color(0xFFF4ECE1);
  static const paperFold = Color(0xFFCCAA80);
  static const ink       = Color(0xFF2C1F14);
  static const inkLight  = Color(0xFF5C4030);
  static const inkFaint  = Color(0xFF8C7060);
  static const inkHint   = Color(0xFFB89A84);
  static const wax0      = Color(0xFFD4506A);
  static const wax1      = Color(0xFFE06888);
  static const wax2      = Color(0xFF7A1528);
  static const waxShadow = Color(0xFF8B1A30);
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
// SCREEN ROOT
// ─────────────────────────────────────────────────────────────────────────────

class KhatRequestScreen extends StatefulWidget {
  final KhatRequest request;
  final VoidCallback? onAccept;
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
  _RequestPhase _phase = _RequestPhase.sealed;

  late final AnimationController _breatheCtrl;
  late final AnimationController _sealFadeCtrl;
  late final AnimationController _flapCtrl;
  late final AnimationController _glowBoostCtrl;
  late final AnimationController _paperRiseCtrl;
  late final AnimationController _avatarRevealCtrl;
  late final AnimationController _salutationCtrl;
  late final AnimationController _dividerCtrl;
  late final AnimationController _fieldCtrl;
  late final AnimationController _glowCtrl;
  late final AnimationController _shimmerCtrl;
  late final AnimationController _buttonCtrl;

  late final Animation<double> _sealFadeAnim;
  late final Animation<double> _flapAnim;
  late final Animation<double> _glowBoostAnim;
  late final Animation<double> _paperSlide;
  late final Animation<double> _paperFade;
  late final Animation<double> _paperScale;
  late final Animation<double> _avatarReveal;
  late final Animation<double> _salutationReveal;
  late final Animation<double> _dividerReveal;
  late final Animation<double> _fieldReveal;
  late final Animation<double> _glowAnim;
  late final Animation<double> _shimmerAnim;
  late final Animation<double> _buttonAnim;

  @override
  void initState() {
    super.initState();

    _breatheCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2800),
    )..repeat(reverse: true);

    _sealFadeCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 400),
    );
    _sealFadeAnim = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _sealFadeCtrl, curve: Curves.easeOut),
    );

    _flapCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 820),
    );
    _flapAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _flapCtrl, curve: Curves.easeInOut),
    );

    _glowBoostCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200),
    );
    _glowBoostAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _glowBoostCtrl, curve: Curves.easeOut),
    );

    _paperRiseCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900),
    );
    _paperSlide = Tween<double>(begin: 80.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _paperRiseCtrl,
        curve: const Interval(0.05, 1.0, curve: Curves.easeOutCubic),
      ),
    );
    _paperFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _paperRiseCtrl,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
      ),
    );
    _paperScale = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(
        parent: _paperRiseCtrl,
        curve: const Interval(0.0, 0.85, curve: Curves.easeOutCubic),
      ),
    );

    _avatarRevealCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 500),
    );
    _avatarReveal = CurvedAnimation(
        parent: _avatarRevealCtrl, curve: Curves.easeOut);

    _salutationCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 450),
    );
    _salutationReveal = CurvedAnimation(
        parent: _salutationCtrl, curve: Curves.easeOut);

    _dividerCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 400),
    );
    _dividerReveal = CurvedAnimation(
        parent: _dividerCtrl, curve: Curves.easeOut);

    _fieldCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 500),
    );
    _fieldReveal = CurvedAnimation(
        parent: _fieldCtrl, curve: Curves.easeOut);

    _glowCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 3400),
    )..repeat(reverse: true);
    _glowAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _glowCtrl, curve: Curves.easeInOut),
    );

    _shimmerCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _shimmerAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _shimmerCtrl, curve: Curves.easeInOut),
    );

    _buttonCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 600),
    );
    _buttonAnim = CurvedAnimation(parent: _buttonCtrl, curve: Curves.easeOut);
  }

  Future<void> _openEnvelope() async {
    if (_phase != _RequestPhase.sealed) return;
    HapticFeedback.mediumImpact();
    setState(() => _phase = _RequestPhase.opening);

    _sealFadeCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 280));

    _flapCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 360));

    _glowBoostCtrl.forward();
    _paperRiseCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 200));

    if (mounted) setState(() => _phase = _RequestPhase.open);

    await Future.delayed(const Duration(milliseconds: 180));
    if (mounted) _avatarRevealCtrl.forward();

    await Future.delayed(const Duration(milliseconds: 140));
    if (mounted) _salutationCtrl.forward();

    await Future.delayed(const Duration(milliseconds: 130));
    if (mounted) _dividerCtrl.forward();

    await Future.delayed(const Duration(milliseconds: 120));
    if (mounted) _fieldCtrl.forward();

    await Future.delayed(const Duration(milliseconds: 280));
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

  @override
  void dispose() {
    _breatheCtrl.dispose();
    _sealFadeCtrl.dispose();
    _flapCtrl.dispose();
    _glowBoostCtrl.dispose();
    _paperRiseCtrl.dispose();
    _avatarRevealCtrl.dispose();
    _salutationCtrl.dispose();
    _dividerCtrl.dispose();
    _fieldCtrl.dispose();
    _glowCtrl.dispose();
    _shimmerCtrl.dispose();
    _buttonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq        = MediaQuery.of(context);
    final isCompact = mq.size.height < 700;

    return Scaffold(
      backgroundColor: widget.embedInModal ? Colors.transparent : _K.bg0,
      body: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: RepaintBoundary(
              child: _AtmosphericBg(
                glowAnim:  _glowAnim,
                boostAnim: _glowBoostAnim,
              ),
            ),
          ),
          Scaffold(
            resizeToAvoidBottomInset: false,
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: Column(
                children: [
                  _RequestHeader(
                    onBack: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: (_phase == _RequestPhase.sealed ||
                            _phase == _RequestPhase.opening)
                        ? _SealedState(
                            phase:       _phase,
                            request:     widget.request,
                            breathe:     _breatheCtrl,
                            flapAnim:    _flapAnim,
                            sealAnim:    _sealFadeAnim,
                            shimmer:     _shimmerAnim,
                            onTap:       _openEnvelope,
                          )
                        : _OpenState(
                            request:          widget.request,
                            isCompact:        isCompact,
                            paperSlide:       _paperSlide,
                            paperFade:        _paperFade,
                            paperScale:       _paperScale,
                            avatarReveal:     _avatarReveal,
                            salutationReveal: _salutationReveal,
                            dividerReveal:    _dividerReveal,
                            fieldReveal:      _fieldReveal,
                            buttonAnim:       _buttonAnim,
                            onAccept:         _handleAccept,
                            onIgnore:         _handleIgnore,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ATMOSPHERIC BACKGROUND
// ─────────────────────────────────────────────────────────────────────────────

class _AtmosphericBg extends StatelessWidget {
  final Animation<double> glowAnim;
  final Animation<double> boostAnim;
  const _AtmosphericBg({required this.glowAnim, required this.boostAnim});

  @override
  Widget build(BuildContext context) {
    final sz = MediaQuery.sizeOf(context);
    return AnimatedBuilder(
      animation: Listenable.merge([glowAnim, boostAnim]),
      builder: (_, __) {
        final t     = glowAnim.value;
        final boost = boostAnim.value;
        final rA = (0x30 + (0x28 * t) + (0x30 * boost)).round().clamp(0, 0xFF);
        final lA = (0x28 + (0x20 * (1 - t)) + (0x28 * boost)).round().clamp(0, 0xFF);
        final cA = (0x15 + (0x18 * t) + (0x20 * boost)).round().clamp(0, 0xFF);
        return Container(
          color: _K.bg0,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft, end: Alignment.bottomRight,
                    colors: [_K.bg1, _K.bg0, _K.bg2, _K.bg0],
                  ),
                ),
              ),
              Positioned(
                top: -100, left: -80,
                child: _GlowOrb(size: 440,
                    color: Color.fromARGB(rA, 0xE8, 0x70, 0x9A)),
              ),
              Positioned(
                bottom: -120, right: -90,
                child: _GlowOrb(size: 480,
                    color: Color.fromARGB(lA, 0xB0, 0x6E, 0xD4)),
              ),
              Positioned(
                top: sz.height * 0.28, left: sz.width * 0.05,
                child: _GlowOrb(size: 360,
                    color: Color.fromARGB(cA, 0xE8, 0xB4, 0xD0)),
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
  final Color  color;
  const _GlowOrb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        width: size, height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, Colors.transparent]),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// HEADER
// ─────────────────────────────────────────────────────────────────────────────

class _RequestHeader extends StatelessWidget {
  final VoidCallback onBack;
  const _RequestHeader({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: onBack,
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.07),
                border: Border.all(
                    color: Colors.white.withOpacity(0.13), width: 1),
              ),
              child: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white70, size: 15),
            ),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Khat',
                  style: TextStyle(
                    fontFamily: 'Georgia', fontSize: 19,
                    fontWeight: FontWeight.w600, color: Colors.white,
                    letterSpacing: 0.5,
                  )),
              Text('A letter arrived for you.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.white.withOpacity(0.45),
                    letterSpacing: 0.3,
                  )),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SEALED STATE
// ─────────────────────────────────────────────────────────────────────────────

class _SealedState extends StatelessWidget {
  final _RequestPhase       phase;
  final KhatRequest         request;
  final AnimationController breathe;
  final Animation<double>   flapAnim;
  final Animation<double>   sealAnim;
  final Animation<double>   shimmer;
  final VoidCallback        onTap;

  const _SealedState({
    required this.phase,
    required this.request,
    required this.breathe,
    required this.flapAnim,
    required this.sealAnim,
    required this.shimmer,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isOpening = phase == _RequestPhase.opening;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedOpacity(
            opacity:  isOpening ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 320),
            child: _SenderPreview(request: request),
          ),
          const SizedBox(height: 36),
          GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedBuilder(
              animation: Listenable.merge([breathe, flapAnim]),
              builder: (_, __) {
                final b      = breathe.value;
                final floatY = -9.0 * b;
                final rotate = 0.035 * math.sin(b * math.pi);
                final scale  = 1.0 + 0.012 * math.sin(b * math.pi);
                return Transform.translate(
                  offset: Offset(0, floatY),
                  child: Transform.rotate(
                    angle: rotate,
                    child: Transform.scale(
                      scale: scale,
                      child: RepaintBoundary(
                        child: _EnvelopeWidget(
                          flapProgress: flapAnim.value,
                          sealOpacity:  sealAnim.value,
                          shimmer:      shimmer,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 28),
          AnimatedOpacity(
            opacity:  isOpening ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 280),
            child: Column(
              children: [
                Text('Tap to open',
                    style: TextStyle(
                      fontFamily: 'Georgia', fontSize: 14,
                      fontStyle: FontStyle.italic,
                      color: Colors.white.withOpacity(0.45),
                      letterSpacing: 1.4,
                    )),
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

class _SenderPreview extends StatelessWidget {
  final KhatRequest request;
  const _SenderPreview({required this.request});

  @override
  Widget build(BuildContext context) {
    final url      = request.senderAvatarUrl?.trim() ?? '';
    final hasPhoto = url.isNotEmpty;
    return Column(
      children: [
        Container(
          width: 72, height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [_K.roseMid, _K.lavender],
            ),
            boxShadow: [BoxShadow(color: _K.roseMid.withOpacity(0.45),
                blurRadius: 28, spreadRadius: 2)],
            border: Border.all(color: Colors.white.withOpacity(0.22), width: 2),
          ),
          child: ClipOval(
            child: hasPhoto
                ? Image.network(url, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _Initials(name: request.senderName))
                : _Initials(name: request.senderName),
          ),
        ),
        const SizedBox(height: 14),
        Text(request.senderName,
            style: const TextStyle(
              fontFamily: 'Georgia', fontSize: 22,
              fontWeight: FontWeight.w600, color: Colors.white,
              letterSpacing: 0.2,
            )),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.mail_outline_rounded, size: 12,
                color: _K.roseMid.withOpacity(0.75)),
            const SizedBox(width: 5),
            Text('wrote you a Khat',
                style: TextStyle(fontSize: 13,
                    color: _K.roseMid.withOpacity(0.75),
                    letterSpacing: 0.3)),
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// OPEN STATE
// ─────────────────────────────────────────────────────────────────────────────

class _OpenState extends StatelessWidget {
  final KhatRequest           request;
  final bool                  isCompact;
  final Animation<double>     paperSlide;
  final Animation<double>     paperFade;
  final Animation<double>     paperScale;
  final Animation<double>     avatarReveal;
  final Animation<double>     salutationReveal;
  final Animation<double>     dividerReveal;
  final Animation<double>     fieldReveal;
  final Animation<double>     buttonAnim;
  final VoidCallback          onAccept;
  final VoidCallback          onIgnore;

  const _OpenState({
    required this.request,
    required this.isCompact,
    required this.paperSlide,
    required this.paperFade,
    required this.paperScale,
    required this.avatarReveal,
    required this.salutationReveal,
    required this.dividerReveal,
    required this.fieldReveal,
    required this.buttonAnim,
    required this.onAccept,
    required this.onIgnore,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([paperSlide, paperFade, buttonAnim]),
      builder: (context, _) {
        return Column(
          children: [
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  FadeTransition(
                    opacity: paperFade,
                    child: Transform.translate(
                      offset: Offset(0, paperSlide.value),
                      child: Transform.scale(
                        scale: paperScale.value,
                        child: _LuxuryPaper(
                          request:          request,
                          isCompact:        isCompact,
                          avatarReveal:     avatarReveal,
                          salutationReveal: salutationReveal,
                          dividerReveal:    dividerReveal,
                          fieldReveal:      fieldReveal,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Transform.translate(
              offset: Offset(0, 44.0 * (1.0 - buttonAnim.value)),
              child: Opacity(
                opacity: buttonAnim.value,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    isCompact ? 4  : 8,
                    20,
                    isCompact ? 14 : 22,
                  ),
                  child: _ActionButtons(
                    onAccept: onAccept,
                    onIgnore: onIgnore,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// LUXURY PAPER WITH DECKLE EDGE DESIGN CUT
// ─────────────────────────────────────────────────────────────────────────────

class _LuxuryPaper extends StatelessWidget {
  final KhatRequest           request;
  final bool                  isCompact;
  final Animation<double>     avatarReveal;
  final Animation<double>     salutationReveal;
  final Animation<double>     dividerReveal;
  final Animation<double>     fieldReveal;

  const _LuxuryPaper({
    required this.request,
    required this.isCompact,
    required this.avatarReveal,
    required this.salutationReveal,
    required this.dividerReveal,
    required this.fieldReveal,
  });

  @override
  Widget build(BuildContext context) {
    final hPad = isCompact ? 18.0 : 20.0;
    final vPad = isCompact ? 10.0 : 14.0;

    return SizedBox(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
        child: RepaintBoundary(
          child: Container(
            decoration: const BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: Colors.black45,
                  blurRadius: 32,
                  offset: Offset(0, 16),
                ),
              ],
            ),
            child: ClipPath(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const _PaperTexture(),
                  SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      isCompact ? 22 : 26,
                      isCompact ? 24 : 30,
                      isCompact ? 22 : 26,
                      isCompact ? 20 : 24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FadeTransition(
                          opacity: avatarReveal,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.12),
                              end:   Offset.zero,
                            ).animate(avatarReveal),
                            child: _PaperSenderHeader(
                              request:   request,
                              isCompact: isCompact,
                            ),
                          ),
                        ),
                        SizedBox(height: isCompact ? 14 : 18),
                        FadeTransition(
                          opacity: dividerReveal,
                          child: const _GoldRule(),
                        ),
                        SizedBox(height: isCompact ? 14 : 18),
                        FadeTransition(
                          opacity: salutationReveal,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.10),
                              end:   Offset.zero,
                            ).animate(salutationReveal),
                            child: Text(
                              'Dear You,',
                              style: GoogleFonts.msMadi(
                                fontSize: isCompact ? 26 : 30,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF4A3F35),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: isCompact ? 6 : 8),
                        FadeTransition(
                          opacity: fieldReveal,
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: isCompact ? 2 : 4),
                            child: Text(
                              request.message,
                              style: GoogleFonts.msMadi(
                                fontSize: isCompact ? 24 : 27,
                                height: 1.25,
                                color: _K.ink.withValues(alpha: 0.9),
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: isCompact ? 16 : 22),
                        FadeTransition(
                          opacity: fieldReveal,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'With warmth,',
                                    style: GoogleFonts.msMadi(
                                      fontSize: isCompact ? 18 : 22,
                                      color: const Color(0xFF706050),
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    request.senderName,
                                    style: GoogleFonts.msMadi(
                                      fontSize: isCompact ? 26 : 30,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF8B254C),
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              Text(
                                _timeAgo(request.sentAt),
                                style: const TextStyle(
                                  fontFamily: 'Georgia',
                                  fontSize: 11,
                                  fontStyle: FontStyle.italic,
                                  color: Color(0xFF8C7060),
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              clipper: _TornPaperClipper(),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PAPER SENDER HEADER
// ─────────────────────────────────────────────────────────────────────────────

class _PaperSenderHeader extends StatelessWidget {
  final KhatRequest request;
  final bool        isCompact;
  const _PaperSenderHeader({required this.request, required this.isCompact});

  @override
  Widget build(BuildContext context) {
    final url      = request.senderAvatarUrl?.trim() ?? '';
    final hasPhoto = url.isNotEmpty;
    final sz       = isCompact ? 44.0 : 50.0;

    return Row(
      children: [
        Container(
          width: sz, height: sz,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [_K.roseMid, _K.lavender],
            ),
            boxShadow: [BoxShadow(color: _K.roseMid.withOpacity(0.32),
                blurRadius: 12, spreadRadius: 1)],
            border: Border.all(color: _K.gold.withOpacity(0.60), width: 1.5),
          ),
          child: ClipOval(
            child: hasPhoto
                ? Image.network(url, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        _Initials(name: request.senderName, dark: true))
                : _Initials(name: request.senderName, dark: true),
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(request.senderName,
                style: TextStyle(
                  fontFamily:    'Georgia',
                  fontSize:      isCompact ? 17 : 19,
                  fontWeight: FontWeight.w700,
                  color:         _K.ink,
                  letterSpacing: 0.15,
                )),
            const SizedBox(height: 2),
            Text('${request.senderName} wrote something for you',
                style: TextStyle(
                  fontSize:      isCompact ? 11 : 12,
                  color:         _K.inkLight,
                  letterSpacing: 0.2,
                )),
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
  final double            flapProgress;
  final double            sealOpacity;
  final Animation<double> shimmer;

  const _EnvelopeWidget({
    required this.flapProgress,
    required this.sealOpacity,
    required this.shimmer,
  });

  @override
  Widget build(BuildContext context) {
    const w     = 238.0;
    const h     = 162.0;
    const flapH = 76.0;

    return SizedBox(
      width: w, height: h + flapH,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(bottom: 0, left: 0, right: 0,
              child: _EnvelopeBody(width: w, height: h)),
          Positioned(
            bottom: h - 18, left: 0, right: 0,
            child: Container(
              height: 18,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Colors.black.withValues(alpha: 0.10), Colors.transparent],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: h / 2 - 22, left: w / 2 - 22,
            child: Opacity(
              opacity: sealOpacity.clamp(0.0, 1.0),
              child: _WaxSeal(shimmer: shimmer),
            ),
          ),
          Positioned(
            top: 0, left: 0, right: 0,
            child: _EnvelopeFlap(width: w, flapH: flapH,
                flapProgress: flapProgress),
          ),
        ],
      ),
    );
  }
}

class _EnvelopeBody extends StatelessWidget {
  final double width, height;
  const _EnvelopeBody({required this.width, required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width, height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        gradient: const LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [_K.paper0, _K.paper1],
        ),
        boxShadow: [
          BoxShadow(color: _K.gold.withValues(alpha: 0.22),
              blurRadius: 36, spreadRadius: 1, offset: const Offset(0, 10)),
          BoxShadow(color: Colors.black.withValues(alpha: 0.32),
              blurRadius: 60, offset: const Offset(0, 24)),
          BoxShadow(color: Colors.white.withValues(alpha: 0.35),
              blurRadius: 0, offset: const Offset(0, -1)),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: _K.gold.withValues(alpha: 0.55), width: 1.0),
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

class _EnvelopeFoldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final faint = Paint()
      ..color = _K.paperFold.withValues(alpha: 0.28)
      ..strokeWidth = 0.7
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(0, s.height),
        Offset(s.width / 2, s.height * 0.48), faint);
    canvas.drawLine(Offset(s.width, s.height),
        Offset(s.width / 2, s.height * 0.48), faint);
    final grain = Paint()
      ..color = _K.paperFold.withValues(alpha: 0.06)
      ..strokeWidth = 0.5;
    for (var i = 0; i < 8; i++) {
      final y = s.height * 0.55 + i * 10.0;
      canvas.drawLine(
          Offset(s.width * 0.12, y), Offset(s.width * 0.88, y), grain);
    }
  }

  @override
  bool shouldRepaint(_EnvelopeFoldPainter o) => false;
}

class _EnvelopeFlap extends StatelessWidget {
  final double width, flapH, flapProgress;
  const _EnvelopeFlap({
    required this.width, required this.flapH, required this.flapProgress,
  });

  @override
  Widget build(BuildContext context) {
    return Transform(
      alignment: Alignment.bottomCenter,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0008)
        ..rotateX(-math.pi * flapProgress),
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
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0xFFF0E4D4), _K.paper1],
      ).createShader(Rect.fromLTWH(0, 0, s.width, s.height));
    final border = Paint()
      ..color = _K.gold.withValues(alpha: 0.60)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.08)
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

// ─────────────────────────────────────────────────────────────────────────────
// WAX SEAL
// ─────────────────────────────────────────────────────────────────────────────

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
          width: 44, height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              center: Alignment(-0.3 + 0.2 * t, -0.3 + 0.2 * t),
              colors: [Color.lerp(_K.wax0, _K.wax1, t)!, _K.wax2],
            ),
            boxShadow: [
              BoxShadow(color: _K.waxShadow.withValues(alpha: 0.55),
                  blurRadius: 14, spreadRadius: 1),
              BoxShadow(color: _K.gold.withValues(alpha: 0.15 + 0.15 * t),
                  blurRadius: 8),
            ],
            border: Border.all(
                color: _K.goldLight.withValues(alpha: 0.35 + 0.25 * t), width: 1),
          ),
          child: const Center(
            child: Text('خ',
                style: TextStyle(
                  fontSize: 18, color: Colors.white,
                  fontFamily: 'Georgia', fontWeight: FontWeight.bold,
                )),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PAPER TEXTURE — WITH BURNED RADIAL SHADING AND ORGANIC PARTICLES
// ─────────────────────────────────────────────────────────────────────────────

class _PaperTexture extends StatelessWidget {
  const _PaperTexture();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _PaperTexturePainter());
}

class _PaperTexturePainter extends CustomPainter {
  static final _rng = math.Random(42);

  @override
  void paint(Canvas canvas, Size s) {
    final rect = Offset.zero & s;

    final paperPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFFAF4E8),
          Color(0xFFF3E8D4),
          Color(0xFFEADCC3),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, paperPaint);

    final rule = Paint()
      ..color = const Color(0xFFCCAA80).withValues(alpha: 0.065)
      ..strokeWidth = 0.5;
    for (var i = 0; i < 40; i++) {
      final y = 142.0 + i * 32.5; 
      if (y > s.height - 40) break;
      canvas.drawLine(Offset(20, y), Offset(s.width - 20, y), rule);
    }

    final burnPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.88,
        colors: [
          Colors.transparent,
          const Color(0x125C4030),
          const Color(0x753A2010),
        ],
        stops: const [0.55, 0.84, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, burnPaint);

    final speck = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 150; i++) {
      speck.color = const Color(0x0F5C4030).withValues(alpha: _rng.nextDouble() * 0.04);
      canvas.drawCircle(
        Offset(_rng.nextDouble() * s.width, _rng.nextDouble() * s.height),
        _rng.nextDouble() * 1.4,
        speck,
      );
    }
  }

  @override
  bool shouldRepaint(_PaperTexturePainter o) => false;
}

// ─────────────────────────────────────────────────────────────────────────────
// MATHEMATICAL DECKLE CUT FRAME CLIPPER
// ─────────────────────────────────────────────────────────────────────────────

class _TornPaperClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    final random = math.Random(42);

    void drawTornEdge(Offset start, Offset end, int segments) {
      final dx = (end.dx - start.dx) / segments;
      final dy = (end.dy - start.dy) / segments;

      for (int i = 1; i <= segments; i++) {
        final targetX = start.dx + (dx * i);
        final targetY = start.dy + (dy * i);
        double deviation = (random.nextDouble() - 0.5) * 1.9;
        
        if (dx == 0) {
          path.lineTo(targetX + deviation, targetY);
        } else {
          path.lineTo(targetX, targetY + deviation);
        }
      }
    }

    path.moveTo(2, 2);
    drawTornEdge(const Offset(2, 2), Offset(size.width - 2, 2), 65);
    drawTornEdge(Offset(size.width - 2, 2), Offset(size.width - 2, size.height - 2), 85);
    drawTornEdge(Offset(size.width - 2, size.height - 2), Offset(2, size.height - 2), 65);
    drawTornEdge(Offset(2, size.height - 2), const Offset(2, 2), 85);
    path.close();

    return path;
  }

  @override
  bool shouldReclip(_TornPaperClipper oldClipper) => false;
}

// ─────────────────────────────────────────────────────────────────────────────
// GOLD RULE
// ─────────────────────────────────────────────────────────────────────────────

class _GoldRule extends StatelessWidget {
  const _GoldRule();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Container(height: 0.7,
            decoration: BoxDecoration(gradient: LinearGradient(
                colors: [Colors.transparent, _K.gold.withValues(alpha: 0.55)])))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9),
          child: Row(children: [
            Icon(Icons.diamond_outlined, size: 7,
                color: _K.gold.withValues(alpha: 0.70)),
            const SizedBox(width: 5),
            Icon(Icons.favorite_rounded, size: 9,
                color: const Color(0xFFC05070).withValues(alpha: 0.65)),
            const SizedBox(width: 5),
            Icon(Icons.diamond_outlined, size: 7,
                color: _K.gold.withValues(alpha: 0.70)),
          ]),
        ),
        Expanded(child: Container(height: 0.7,
            decoration: BoxDecoration(gradient: LinearGradient(
                colors: [_K.gold.withValues(alpha: 0.55), Colors.transparent])))),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ORNAMENTAL RULE
// ─────────────────────────────────────────────────────────────────────────────

class _OrnamentalRule extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _FadeLine(rtl: true),
        const SizedBox(width: 8),
        Icon(Icons.favorite_rounded, size: 7,
            color: _K.roseMid.withValues(alpha: 0.55)),
        const SizedBox(width: 8),
        _FadeLine(rtl: false),
      ],
    );
  }
}

class _FadeLine extends StatelessWidget {
  final bool rtl;
  const _FadeLine({required this.rtl});

  @override
  Widget build(BuildContext context) => Container(
        width: 32, height: 0.7,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: rtl
                ? [Colors.transparent, Colors.white.withValues(alpha: 0.22)]
                : [Colors.white.withValues(alpha: 0.22), Colors.transparent],
          ),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// INITIALS AVATAR FALLBACK
// ─────────────────────────────────────────────────────────────────────────────

class _Initials extends StatelessWidget {
  final String name;
  final bool   dark;
  const _Initials({required this.name, this.dark = false});

  @override
  Widget build(BuildContext context) => Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: TextStyle(
            fontFamily: 'Georgia', fontSize: 19,
            fontWeight: FontWeight.w700,
            color: dark ? _K.ink : Colors.white,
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

class _ActionButtonsState extends State<_ActionButtons>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressCtrl;
  late final Animation<double>   _pressScale;
  bool _ignoreDown = false;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration:        const Duration(milliseconds: 100),
      reverseDuration: const Duration(milliseconds: 160),
    );
    _pressScale = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _pressCtrl, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() { _pressCtrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTapDown: (_) { HapticFeedback.lightImpact(); _pressCtrl.forward(); },
          onTapUp: (_) { _pressCtrl.reverse(); widget.onAccept(); },
          onTapCancel: () => _pressCtrl.reverse(),
          child: ScaleTransition(
            scale: _pressScale,
            child: Container(
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [Color(0xFFE8609A), Color(0xFFAA60D4)],
                ),
                boxShadow: [
                  BoxShadow(color: _K.rose.withValues(alpha: 0.52),
                      blurRadius: 26, offset: const Offset(0, 8)),
                  BoxShadow(color: _K.lavender.withValues(alpha: 0.28),
                      blurRadius: 44, spreadRadius: 2),
                ],
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.favorite_rounded, size: 15, color: Colors.white),
                  const SizedBox(width: 9),
                  Text('Open Conversation',
                      style: TextStyle(
                        fontSize: 15.5, fontWeight: FontWeight.w600,
                        letterSpacing: 0.2, color: Colors.white,
                      )),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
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
                  color: Colors.white.withValues(alpha: 0.42),
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}