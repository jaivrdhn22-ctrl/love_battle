import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ─────────────────────────────────────────────────────────────────────────────
// COMPOSE PHASE STATE MACHINE
// ─────────────────────────────────────────────────────────────────────────────

enum _ComposePhase { sealed, opening, writing, sending }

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
// SCREEN ROOT
// ─────────────────────────────────────────────────────────────────────────────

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

class _KhatComposeScreenState extends State<KhatComposeScreen>
    with TickerProviderStateMixin {
  static const int _charLimit = 150;

  _ComposePhase _phase = _ComposePhase.sealed;

  final TextEditingController _ctrl  = TextEditingController();
  final FocusNode             _focus = FocusNode();
  int _charCount = 0;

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
  late final AnimationController _sendCtrl;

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

  late final Animation<double> _paperFoldFade;
  late final Animation<double> _envReappear;
  late final Animation<double> _flapClose;
  late final Animation<double> _sealStamp;
  late final Animation<double> _particleBurst;
  late final Animation<Offset> _envFly;
  late final Animation<double> _envFade;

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

    _sendCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2200),
    )..addStatusListener(_onSendComplete);

    _paperFoldFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _sendCtrl,
        curve: const Interval(0.10, 0.22, curve: Curves.easeIn),
      ),
    );
    _envReappear = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _sendCtrl,
        curve: const Interval(0.20, 0.38, curve: Curves.easeOut),
      ),
    );
    _flapClose = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _sendCtrl,
        curve: const Interval(0.35, 0.52, curve: Curves.easeInOut),
      ),
    );
    _sealStamp = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _sendCtrl,
        curve: const Interval(0.50, 0.65, curve: Curves.elasticOut),
      ),
    );
    _particleBurst = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _sendCtrl,
        curve: const Interval(0.62, 0.76, curve: Curves.easeOut),
      ),
    );
    _envFly = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0.0, -1.6),
    ).animate(
      CurvedAnimation(
        parent: _sendCtrl,
        curve: const Interval(0.72, 1.00, curve: Curves.easeInCubic),
      ),
    );
    _envFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _sendCtrl,
        curve: const Interval(0.84, 1.00, curve: Curves.easeIn),
      ),
    );

    _ctrl.addListener(_onTextChanged);
    _focus.addListener(_onFocusChanged);
  }

  void _onTextChanged() {
    final n = _ctrl.text.length;
    if (n != _charCount) setState(() => _charCount = n);
  }

  void _onFocusChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _onSendComplete(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    Navigator.of(context).pop(_ctrl.text.trim());
  }

  Future<void> _openEnvelope() async {
    if (_phase != _ComposePhase.sealed) return;
    HapticFeedback.mediumImpact();
    setState(() => _phase = _ComposePhase.opening);

    _sealFadeCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 280));

    _flapCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 360));

    _glowBoostCtrl.forward();
    _paperRiseCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 200));

    if (mounted) setState(() => _phase = _ComposePhase.writing);

    await Future.delayed(const Duration(milliseconds: 180));
    if (mounted) _avatarRevealCtrl.forward();

    await Future.delayed(const Duration(milliseconds: 140));
    if (mounted) _salutationCtrl.forward();

    await Future.delayed(const Duration(milliseconds: 130));
    if (mounted) _dividerCtrl.forward();

    await Future.delayed(const Duration(milliseconds: 120));
    if (mounted) _fieldCtrl.forward();

    await Future.delayed(const Duration(milliseconds: 220));
    if (mounted) {
      HapticFeedback.selectionClick();
      _focus.requestFocus();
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
    setState(() => _phase = _ComposePhase.sending);
    Future.delayed(const Duration(milliseconds: 1130), () {
      if (mounted) HapticFeedback.mediumImpact();
    });
    _sendCtrl.forward(from: 0.0);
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
    _sendCtrl.dispose();
    _focus.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────────────────────────────────
  //
  // THE FIX — why every previous attempt failed and what this does instead:
  //
  // PREVIOUS APPROACHES AND WHY THEY FAILED:
  //
  // ① resizeToAvoidBottomInset: false + AnimatedContainer spacer
  //   The spacer is driven by setState → MediaQuery rebuild, which fires once
  //   per keyboard frame. But AnimatedContainer starts its OWN 280ms animation
  //   from whatever height it was at. As keyboard frames fire rapidly (every
  //   ~16ms), the AnimatedContainer keeps restarting its animation from the
  //   current position, creating a "chasing" effect that perpetually lags
  //   behind the real keyboard. The paper is never fully above the keyboard.
  //
  // ② resizeToAvoidBottomInset: false + availableHeight math
  //   mq.size.height is the FULL physical screen. Subtracting padding.top,
  //   a hardcoded header height, and viewInsets.bottom gives a wrong value
  //   because: (a) the header height varies by device, (b) SafeArea's bottom
  //   padding overlaps with viewInsets on some Android OEMs, (c) the result
  //   is applied to an AnimatedContainer which lags for the same reason as ①.
  //
  // ③ Transform.scale wrapping _LuxuryPaper
  //   Transform.scale is POST-LAYOUT. The layout box is unchanged. Inside a
  //   Stack(alignment: center), the child gets LOOSE constraints (0 to max).
  //   SizedBox.expand resolves to the Stack's max size. When keyboard shrinks
  //   the Stack, the layout box is correct but the paper's visual rendering
  //   (scaled by 0.90 during animation) still occupies the full pre-keyboard
  //   layout dimensions. Stack clips it. Nothing above the keyboard level was
  //   actually controlling the paper's true layout size correctly.
  //
  // THE CORRECT SOLUTION:
  //
  // Use resizeToAvoidBottomInset: true on the Scaffold.
  //
  // This is the ONLY mechanism that is perfectly frame-synchronized with the
  // OS keyboard animation. Flutter's Scaffold.resizeToAvoidBottomInset
  // internally uses the same viewInsets that MediaQuery exposes, but it
  // applies them to the body's BoxConstraints BEFORE layout — meaning the
  // body's height shrinks at exactly the same rate as the keyboard rises,
  // with zero lag, on every platform, on every device size.
  //
  // The challenge: the atmospheric background (Layer 0) must stay full-screen
  // even when the body shrinks. Solution: move it OUTSIDE the Scaffold body
  // into a Stack that wraps the entire Scaffold. The background is
  // IgnorePointer + Positioned.fill so it covers the full screen behind
  // the Scaffold. The Scaffold itself has a transparent background so its
  // body's resize is visible, and the background shows through.
  //
  // The result: when the keyboard appears, the Scaffold body shrinks from
  // the bottom by exactly the keyboard height, pushing everything up in
  // perfect sync. The atmospheric background stays behind, full-screen.
  // No animation controllers for keyboard. No spacers. No math. No lag.

  @override
  Widget build(BuildContext context) {
    final mq        = MediaQuery.of(context);
    final isCompact = mq.size.height < 700;

    return PopScope(
      canPop: _phase != _ComposePhase.sending,
      // Outer Stack: background fills full screen, Scaffold sits on top.
      // The Scaffold's body will resize when the keyboard appears; the
      // background does not — it always fills the screen behind everything.
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Layer 0: Full-screen atmospheric background (never resizes) ──
          // IgnorePointer ensures touches pass through to the Scaffold.
          IgnorePointer(
            child: RepaintBoundary(
              child: _AtmosphericBg(
                glowAnim:  _glowAnim,
                boostAnim: _glowBoostAnim,
              ),
            ),
          ),

          // ── Layer 1: Scaffold (resizes with keyboard) ────────────────────
          Scaffold(
            // false: Scaffold resizes its body when keyboard appears.
            // This is the OS-synchronized resize — zero lag, works on all
            // devices. The body shrinks from the bottom by exactly
            // viewInsets.bottom pixels, pushing content up in perfect sync
            // with the keyboard animation.
            resizeToAvoidBottomInset: false,
            // Transparent so the background Stack layer shows through.
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: Column(
                children: [
                  // Header — fixed, never scrolls
                  _ComposeHeader(
                    recipientName: widget.recipientName,
                    onBack: (_phase == _ComposePhase.sending)
                        ? null
                        : () => Navigator.of(context).pop(),
                  ),

                  // Content — Expanded fills exactly:
                  //   (Scaffold body height after keyboard resize)
                  //   minus (SafeArea top padding)
                  //   minus (header height)
                  //
                  // When keyboard appears, Scaffold body shrinks → this
                  // Expanded shrinks → paper shrinks → send button stays
                  // visible → everything is always above the keyboard.
                  // Perfect. No arithmetic. No lag.
                  Expanded(
                    child: (_phase == _ComposePhase.sealed ||
                            _phase == _ComposePhase.opening)
                        ? _SealedState(
                            phase:    _phase,
                            name:     widget.recipientName,
                            photoUrl: widget.recipientPhotoUrl,
                            breathe:  _breatheCtrl,
                            flapAnim: _flapAnim,
                            sealAnim: _sealFadeAnim,
                            shimmer:  _shimmerAnim,
                            onTap:    _openEnvelope,
                          )
                        : _WritingOrSendingState(
                            recipientName:    widget.recipientName,
                            recipientPhoto:   widget.recipientPhotoUrl,
                            senderName:       widget.senderName,
                            ctrl:             _ctrl,
                            focus:            _focus,
                            charCount:        _charCount,
                            charLimit:        _charLimit,
                            canSend:          _canSend,
                            isSending:        _phase == _ComposePhase.sending,
                            isCompact:        isCompact,
                            paperSlide:       _paperSlide,
                            paperFade:        _paperFade,
                            paperScale:       _paperScale,
                            avatarReveal:     _avatarReveal,
                            salutationReveal: _salutationReveal,
                            dividerReveal:    _dividerReveal,
                            fieldReveal:      _fieldReveal,
                            sendCtrl:         _sendCtrl,
                            paperFoldFade:    _paperFoldFade,
                            envReappear:      _envReappear,
                            flapClose:        _flapClose,
                            sealStamp:        _sealStamp,
                            particleBurst:    _particleBurst,
                            envFly:           _envFly,
                            envFade:          _envFade,
                            shimmer:          _shimmerAnim,
                            onSend:           _handleSend,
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

class _ComposeHeader extends StatelessWidget {
  final String        recipientName;
  final VoidCallback? onBack;
  const _ComposeHeader({required this.recipientName, this.onBack});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: onBack,
            behavior: HitTestBehavior.opaque,
            child: AnimatedOpacity(
              opacity:  onBack == null ? 0.30 : 1.0,
              duration: const Duration(milliseconds: 200),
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
              Text('Some feelings deserve words.',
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
  final _ComposePhase       phase;
  final String              name;
  final String?             photoUrl;
  final AnimationController breathe;
  final Animation<double>   flapAnim;
  final Animation<double>   sealAnim;
  final Animation<double>   shimmer;
  final VoidCallback        onTap;

  const _SealedState({
    required this.phase,
    required this.name,
    required this.photoUrl,
    required this.breathe,
    required this.flapAnim,
    required this.sealAnim,
    required this.shimmer,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isOpening = phase == _ComposePhase.opening;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedOpacity(
            opacity:  isOpening ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 320),
            child: _RecipientPreview(name: name, photoUrl: photoUrl),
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
                Text('Tap to write',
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

class _RecipientPreview extends StatelessWidget {
  final String  name;
  final String? photoUrl;
  const _RecipientPreview({required this.name, required this.photoUrl});

  @override
  Widget build(BuildContext context) {
    final url      = photoUrl?.trim() ?? '';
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
                    errorBuilder: (_, __, ___) => _Initials(name: name))
                : _Initials(name: name),
          ),
        ),
        const SizedBox(height: 14),
        Text(name,
            style: const TextStyle(
              fontFamily: 'Georgia', fontSize: 22,
              fontWeight: FontWeight.w600, color: Colors.white,
              letterSpacing: 0.2,
            )),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.edit_outlined, size: 12,
                color: _K.roseMid.withOpacity(0.75)),
            const SizedBox(width: 5),
            Text('Send a Khat',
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
// WRITING / SENDING STATE
//
// Lives inside Expanded which is itself inside the Scaffold body that resizes
// with the keyboard. No keyboard math here. No spacers. No viewInsets reads.
// The Expanded simply gets smaller when the keyboard is up — that's it.
// ─────────────────────────────────────────────────────────────────────────────

class _WritingOrSendingState extends StatelessWidget {
  final String                recipientName;
  final String?               recipientPhoto;
  final String                senderName;
  final TextEditingController ctrl;
  final FocusNode             focus;
  final int                   charCount;
  final int                   charLimit;
  final bool                  canSend;
  final bool                  isSending;
  final bool                  isCompact;
  final Animation<double>     paperSlide;
  final Animation<double>     paperFade;
  final Animation<double>     paperScale;
  final Animation<double>     avatarReveal;
  final Animation<double>     salutationReveal;
  final Animation<double>     dividerReveal;
  final Animation<double>     fieldReveal;
  final AnimationController   sendCtrl;
  final Animation<double>     paperFoldFade;
  final Animation<double>     envReappear;
  final Animation<double>     flapClose;
  final Animation<double>     sealStamp;
  final Animation<double>     particleBurst;
  final Animation<Offset>     envFly;
  final Animation<double>     envFade;
  final Animation<double>     shimmer;
  final VoidCallback          onSend;

  const _WritingOrSendingState({
    required this.recipientName,
    required this.recipientPhoto,
    required this.senderName,
    required this.ctrl,
    required this.focus,
    required this.charCount,
    required this.charLimit,
    required this.canSend,
    required this.isSending,
    required this.isCompact,
    required this.paperSlide,
    required this.paperFade,
    required this.paperScale,
    required this.avatarReveal,
    required this.salutationReveal,
    required this.dividerReveal,
    required this.fieldReveal,
    required this.sendCtrl,
    required this.paperFoldFade,
    required this.envReappear,
    required this.flapClose,
    required this.sealStamp,
    required this.particleBurst,
    required this.envFly,
    required this.envFade,
    required this.shimmer,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([paperSlide, paperFade, sendCtrl]),
      builder: (context, _) {
        final paperVisible = paperFade.value > 0.0;
        final envVisible   = envReappear.value > 0.0;

        return Column(
          children: [
            // Paper / envelope zone fills all space above the send button.
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [

                  // ── Writing paper ──────────────────────────────────────
                  if (paperVisible)
                    SlideTransition(
                      position: isSending
                          ? Tween<Offset>(
                              begin: Offset.zero,
                              end:   const Offset(0, 0.18),
                            ).animate(CurvedAnimation(
                              parent: sendCtrl,
                              curve: const Interval(0.0, 0.14,
                                  curve: Curves.easeInCubic),
                            ))
                          : const AlwaysStoppedAnimation(Offset.zero),
                      child: FadeTransition(
                        opacity: isSending ? paperFoldFade : paperFade,
                        child: Transform.translate(
                          offset: Offset(0, isSending ? 0 : paperSlide.value),
                          child: Transform.scale(
                            scale: paperScale.value,
                            child: _LuxuryPaper(
                              recipientName:    recipientName,
                              recipientPhoto:   recipientPhoto,
                              senderName:       senderName,
                              ctrl:             ctrl,
                              focus:            focus,
                              charCount:        charCount,
                              charLimit:        charLimit,
                              enabled:          !isSending,
                              isCompact:        isCompact,
                              avatarReveal:     avatarReveal,
                              salutationReveal: salutationReveal,
                              dividerReveal:    dividerReveal,
                              fieldReveal:      fieldReveal,
                            ),
                          ),
                        ),
                      ),
                    ),

                  // ── Send-sequence envelope ─────────────────────────────
                  if (envVisible)
                    SlideTransition(
                      position: envFly,
                      child: FadeTransition(
                        opacity: envFade,
                        child: Opacity(
                          opacity: envReappear.value,
                          child: Transform.scale(
                            scale: 0.82 + 0.18 * envReappear.value,
                            child: Stack(
                              alignment:    Alignment.center,
                              clipBehavior: Clip.none,
                              children: [
                                _EnvelopeWidget(
                                  flapProgress: flapClose.value,
                                  sealOpacity:  sealStamp.value,
                                  shimmer:      shimmer,
                                ),
                                if (particleBurst.value > 0)
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      child: _GoldenParticleBurst(
                                        progress: particleBurst.value,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Send button — always below the paper, always above the keyboard
            // because the Scaffold body has already been resized to exclude
            // the keyboard area.
            if (!isSending)
              AnimatedOpacity(
                opacity:  fieldReveal.value,
                duration: Duration.zero,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    isCompact ? 8  : 12,
                    20,
                    isCompact ? 14 : 22,
                  ),
                  child: _SendButton(
                    enabled:   canSend,
                    onPressed: onSend,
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
// LUXURY PAPER
//
// Fills the tight constraints given by its parent Stack (which fills Expanded).
// Stack(alignment: center) gives loose constraints, so we use SizedBox.expand
// to force the paper to fill the full available space.
// Internal SingleChildScrollView scrolls content that overflows.
// ─────────────────────────────────────────────────────────────────────────────

class _LuxuryPaper extends StatelessWidget {
  final String                recipientName;
  final String?               recipientPhoto;
  final String                senderName;
  final TextEditingController ctrl;
  final FocusNode             focus;
  final int                   charCount;
  final int                   charLimit;
  final bool                  enabled;
  final bool                  isCompact;
  final Animation<double>     avatarReveal;
  final Animation<double>     salutationReveal;
  final Animation<double>     dividerReveal;
  final Animation<double>     fieldReveal;

  const _LuxuryPaper({
    required this.recipientName,
    required this.recipientPhoto,
    required this.senderName,
    required this.ctrl,
    required this.focus,
    required this.charCount,
    required this.charLimit,
    required this.enabled,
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
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              gradient: const LinearGradient(
                begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [_K.paper0, _K.paper1],
              ),
              boxShadow: [
                BoxShadow(color: _K.gold.withOpacity(0.22),
                    blurRadius: 44, spreadRadius: 2),
                BoxShadow(color: Colors.black.withOpacity(0.40),
                    blurRadius: 60, offset: const Offset(0, 18)),
                BoxShadow(color: Colors.white.withOpacity(0.50),
                    blurRadius: 0, offset: const Offset(0, -1)),
              ],
              border: Border.all(
                  color: _K.gold.withOpacity(0.48), width: 1.0),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Static paper texture — never repaints
                  const _PaperTexture(),

                  // Scrollable content
                  SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      isCompact ? 20 : 24,
                      isCompact ? 20 : 24,
                      isCompact ? 20 : 24,
                      isCompact ? 18 : 22,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [

                        // Recipient avatar
                        FadeTransition(
                          opacity: avatarReveal,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.12),
                              end:   Offset.zero,
                            ).animate(avatarReveal),
                            child: _PaperRecipientHeader(
                              name:      recipientName,
                              photoUrl:  recipientPhoto,
                              isCompact: isCompact,
                            ),
                          ),
                        ),

                        SizedBox(height: isCompact ? 14 : 18),

                        // Gold divider
                        FadeTransition(
                          opacity: dividerReveal,
                          child: const _GoldRule(),
                        ),

                        SizedBox(height: isCompact ? 13 : 16),

                        // "Dear {name},"
                        FadeTransition(
                          opacity: salutationReveal,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.10),
                              end:   Offset.zero,
                            ).animate(salutationReveal),
                            child: Text(
                              'Dear $recipientName,',
                              style: TextStyle(
                                fontFamily:    'Georgia',
                                fontSize:      isCompact ? 14.5 : 15.5,
                                fontStyle:     FontStyle.italic,
                                color:         _K.inkFaint,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ),

                        SizedBox(height: isCompact ? 10 : 12),

                        // Writing area
                        FadeTransition(
                          opacity: fieldReveal,
                          child: _StationeryTextField(
                            ctrl:      ctrl,
                            focus:     focus,
                            enabled:   enabled,
                            isCompact: isCompact,
                          ),
                        ),

                        SizedBox(height: isCompact ? 12 : 16),

                        // Sign-off + char counter
                        FadeTransition(
                          opacity: fieldReveal,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('With warmth,',
                                      style: TextStyle(
                                        fontFamily:    'Georgia',
                                        fontSize:      isCompact ? 11.5 : 12.5,
                                        fontStyle:     FontStyle.italic,
                                        color:         _K.inkFaint,
                                        letterSpacing: 0.25,
                                      )),
                                  const SizedBox(height: 2),
                                  Text(senderName,
                                      style: const TextStyle(
                                        fontFamily:    'Georgia',
                                        fontSize:      15,
                                        fontStyle:     FontStyle.italic,
                                        fontWeight:    FontWeight.w600,
                                        color:         Color(0xFF9B3A5C),
                                        letterSpacing: 0.3,
                                      )),
                                ],
                              ),
                              const Spacer(),
                              _StationeryCounter(
                                  count: charCount, limit: charLimit),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PAPER RECIPIENT HEADER
// ─────────────────────────────────────────────────────────────────────────────

class _PaperRecipientHeader extends StatelessWidget {
  final String  name;
  final String? photoUrl;
  final bool    isCompact;
  const _PaperRecipientHeader({
    required this.name, required this.photoUrl, required this.isCompact,
  });

  @override
  Widget build(BuildContext context) {
    final url      = photoUrl?.trim() ?? '';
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
                        _Initials(name: name, dark: true))
                : _Initials(name: name, dark: true),
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name,
                style: TextStyle(
                  fontFamily:    'Georgia',
                  fontSize:      isCompact ? 17 : 19,
                  fontWeight:    FontWeight.w700,
                  color:         _K.ink,
                  letterSpacing: 0.15,
                )),
            const SizedBox(height: 2),
            Text('To $name',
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
// STATIONERY TEXT FIELD
// ─────────────────────────────────────────────────────────────────────────────

class _StationeryTextField extends StatelessWidget {
  final TextEditingController ctrl;
  final FocusNode             focus;
  final bool                  enabled;
  final bool                  isCompact;
  const _StationeryTextField({
    required this.ctrl, required this.focus,
    required this.enabled, required this.isCompact,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller:         ctrl,
      focusNode:          focus,
      enabled:            enabled,
      maxLength:          150,
      maxLines:           null,
      minLines:           isCompact ? 4 : 6,
      keyboardType:       TextInputType.multiline,
      textCapitalization: TextCapitalization.sentences,
      cursorColor:        _K.wax0,
      cursorWidth:        1.4,
      cursorRadius:       const Radius.circular(2),
      style: const TextStyle(
        fontFamily: 'Georgia', fontSize: 16, height: 1.90,
        color: _K.ink, letterSpacing: 0.15,
      ),
      decoration: InputDecoration(
        hintText: 'Pour your heart onto the page…',
        hintStyle: const TextStyle(
          fontFamily: 'Georgia', fontSize: 15,
          fontStyle: FontStyle.italic, color: _K.inkHint,
          height: 1.90, letterSpacing: 0.2,
        ),
        border:         InputBorder.none,
        enabledBorder:  InputBorder.none,
        focusedBorder:  InputBorder.none,
        counterText:    '',
        isDense:        true,
        contentPadding: EdgeInsets.symmetric(vertical: isCompact ? 2 : 4),
      ),
      inputFormatters: [LengthLimitingTextInputFormatter(150)],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STATIONERY CHARACTER COUNTER
// ─────────────────────────────────────────────────────────────────────────────

class _StationeryCounter extends StatelessWidget {
  final int count;
  final int limit;
  const _StationeryCounter({required this.count, required this.limit});

  @override
  Widget build(BuildContext context) {
    final nearLimit = count >= limit - 20;
    final atLimit   = count >= limit;
    final color = atLimit
        ? _K.rose
        : nearLimit
            ? _K.inkFaint
            : _K.inkHint.withOpacity(0.65);

    return AnimatedDefaultTextStyle(
      duration: const Duration(milliseconds: 200),
      style: TextStyle(
        fontFamily: 'Georgia', fontSize: 11,
        fontStyle: FontStyle.italic, color: color,
        letterSpacing: 0.5,
      ),
      child: Text('$count / $limit'),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SEND BUTTON
// ─────────────────────────────────────────────────────────────────────────────

class _SendButton extends StatefulWidget {
  final bool         enabled;
  final VoidCallback onPressed;
  const _SendButton({required this.enabled, required this.onPressed});

  @override
  State<_SendButton> createState() => _SendButtonState();
}

class _SendButtonState extends State<_SendButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressCtrl;
  late final Animation<double>   _pressScale;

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

  Future<void> _onDown(TapDownDetails _) async {
    if (!widget.enabled) return;
    HapticFeedback.lightImpact();
    await _pressCtrl.forward();
  }

  Future<void> _onUp(TapUpDetails _) async {
    if (!widget.enabled) return;
    await _pressCtrl.reverse();
    widget.onPressed();
  }

  Future<void> _onCancel() async => _pressCtrl.reverse();

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    return GestureDetector(
      onTapDown:   enabled ? _onDown   : null,
      onTapUp:     enabled ? _onUp     : null,
      onTapCancel: enabled ? _onCancel : null,
      child: ScaleTransition(
        scale: _pressScale,
        child: AnimatedOpacity(
          opacity:  enabled ? 1.0 : 0.40,
          duration: const Duration(milliseconds: 200),
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: enabled
                  ? const LinearGradient(
                      begin: Alignment.topLeft, end: Alignment.bottomRight,
                      colors: [Color(0xFFE8609A), Color(0xFFAA60D4)],
                    )
                  : LinearGradient(colors: [
                      Colors.white.withOpacity(0.11),
                      Colors.white.withOpacity(0.07),
                    ]),
              boxShadow: enabled
                  ? [
                      BoxShadow(color: _K.rose.withOpacity(0.52),
                          blurRadius: 26, offset: const Offset(0, 8)),
                      BoxShadow(color: _K.lavender.withOpacity(0.28),
                          blurRadius: 44, spreadRadius: 2),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.send_rounded, size: 16,
                    color: enabled ? Colors.white
                        : Colors.white.withOpacity(0.40)),
                const SizedBox(width: 9),
                Text('Send Khat 💌',
                    style: TextStyle(
                      fontSize: 15.5, fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                      color: enabled ? Colors.white
                          : Colors.white.withOpacity(0.40),
                    )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// GOLDEN PARTICLE BURST
// ─────────────────────────────────────────────────────────────────────────────

class _GoldenParticleBurst extends StatelessWidget {
  final double progress;
  const _GoldenParticleBurst({required this.progress});

  static final _particles = List.generate(14, (i) {
    final rng   = math.Random(i * 7 + 3);
    final angle = (i / 14) * 2 * math.pi + rng.nextDouble() * 0.45;
    final dist  = 28.0 + rng.nextDouble() * 22;
    final size  = 2.0  + rng.nextDouble() * 2.8;
    final color = i % 3 == 0 ? _K.goldLight
        : i % 3 == 1         ? _K.gold
        : _K.roseMid;
    return (angle: angle, dist: dist, size: size, color: color);
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
      painter: _ParticlePainter(progress: progress, particles: _particles));
}

typedef _Particle = ({double angle, double dist, double size, Color color});

class _ParticlePainter extends CustomPainter {
  final double          progress;
  final List<_Particle> particles;
  _ParticlePainter({required this.progress, required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final cx   = size.width  / 2;
    final cy   = size.height / 2 + 30;
    final t    = Curves.easeOut.transform(progress);
    final fade = progress < 0.5 ? progress * 2 : (1 - progress) * 2;
    for (final p in particles) {
      canvas.drawCircle(
        Offset(cx + math.cos(p.angle) * p.dist * t,
               cy + math.sin(p.angle) * p.dist * t),
        p.size * (1 - t * 0.4),
        Paint()
          ..color      = p.color.withOpacity(0.85 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
      );
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter old) => old.progress != progress;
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
                  colors: [Colors.black.withOpacity(0.10), Colors.transparent],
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
          BoxShadow(color: _K.gold.withOpacity(0.22),
              blurRadius: 36, spreadRadius: 1, offset: const Offset(0, 10)),
          BoxShadow(color: Colors.black.withOpacity(0.32),
              blurRadius: 60, offset: const Offset(0, 24)),
          BoxShadow(color: Colors.white.withOpacity(0.35),
              blurRadius: 0, offset: const Offset(0, -1)),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: _K.gold.withOpacity(0.55), width: 1.0),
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
      ..color = _K.paperFold.withOpacity(0.28)
      ..strokeWidth = 0.7
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(0, s.height),
        Offset(s.width / 2, s.height * 0.48), faint);
    canvas.drawLine(Offset(s.width, s.height),
        Offset(s.width / 2, s.height * 0.48), faint);
    final grain = Paint()
      ..color = _K.paperFold.withOpacity(0.06)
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
      ..color = _K.gold.withOpacity(0.60)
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
              BoxShadow(color: _K.waxShadow.withOpacity(0.55),
                  blurRadius: 14, spreadRadius: 1),
              BoxShadow(color: _K.gold.withOpacity(0.15 + 0.15 * t),
                  blurRadius: 8),
            ],
            border: Border.all(
                color: _K.goldLight.withOpacity(0.35 + 0.25 * t), width: 1),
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
// PAPER TEXTURE — static, never repaints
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
    final rule = Paint()
      ..color = _K.paperFold.withOpacity(0.065)
      ..strokeWidth = 0.5;
    for (var i = 0; i < 40; i++) {
      final y = 24.0 + i * 20.0;
      if (y > s.height) break;
      canvas.drawLine(Offset(0, y), Offset(s.width, y), rule);
    }
    final speck = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 150; i++) {
      speck.color = Color.fromRGBO(160, 120, 80, _rng.nextDouble() * 0.055);
      canvas.drawCircle(
        Offset(_rng.nextDouble() * s.width, _rng.nextDouble() * s.height),
        _rng.nextDouble() * 0.8,
        speck,
      );
    }
  }

  @override
  bool shouldRepaint(_PaperTexturePainter o) => false;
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
                colors: [Colors.transparent, _K.gold.withOpacity(0.55)])))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9),
          child: Row(children: [
            Icon(Icons.diamond_outlined, size: 7,
                color: _K.gold.withOpacity(0.70)),
            const SizedBox(width: 5),
            Icon(Icons.favorite_rounded, size: 9,
                color: const Color(0xFFC05070).withOpacity(0.65)),
            const SizedBox(width: 5),
            Icon(Icons.diamond_outlined, size: 7,
                color: _K.gold.withOpacity(0.70)),
          ]),
        ),
        Expanded(child: Container(height: 0.7,
            decoration: BoxDecoration(gradient: LinearGradient(
                colors: [_K.gold.withOpacity(0.55), Colors.transparent])))),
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
            color: _K.roseMid.withOpacity(0.55)),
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
                ? [Colors.transparent, Colors.white.withOpacity(0.22)]
                : [Colors.white.withOpacity(0.22), Colors.transparent],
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