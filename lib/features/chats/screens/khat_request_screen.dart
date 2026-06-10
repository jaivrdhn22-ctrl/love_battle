import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// Import your custom profile model and screen to make navigation functional
import '../../profile/models/profile_model.dart';
import '../../profile/screens/profile_preview_screen.dart';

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
// UNIFIED PALETTE
// ─────────────────────────────────────────────────────────────────────────────

class _K {
  static const bg0         = Color(0xFF130818);
  static const bg1         = Color(0xFF1E0B2C);
  static const bg2         = Color(0xFF260E38);
  static const rose        = Color(0xFFE8709A);
  static const roseMid     = Color(0xFFE88FB4);
  static const lavender    = Color(0xFFB06ED4);
  static const gold        = Color(0xFFD4AF6A);
  static const goldLight   = Color(0xFFE8CC8A);
  static const paper0      = Color(0xFFFBF9F4);
  static const paper1      = Color(0xFFF5F1E6);
  static const paperFold   = Color(0xFFD9CBBA);
  static const wax0        = Color(0xFFD9425A);
  static const wax1        = Color(0xFFE5536D);
  static const wax2        = Color(0xFF8C182A);
  static const waxShadow   = Color(0xFF4A0512);
  static const charcoalInk = Color(0xFF2D2824);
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
  final String recipientName;
  final VoidCallback? onAccept;
  final VoidCallback? onIgnore;
  final VoidCallback? onViewProfile;
  final bool embedInModal;

  const KhatRequestScreen({
    super.key,
    required this.request,
    this.recipientName = 'Jaivardhan',
    this.onAccept,
    this.onIgnore,
    this.onViewProfile,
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
  late final AnimationController _salutationCtrl;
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
  late final Animation<double> _salutationReveal;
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
      CurvedAnimation(parent: _flapCtrl, curve: Curves.easeInOutCubic),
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
    _paperSlide = Tween<double>(begin: 60.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _paperRiseCtrl,
        curve: const Interval(0.05, 1.0, curve: Curves.fastOutSlowIn),
      ),
    );
    _paperFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _paperRiseCtrl,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
      ),
    );
    _paperScale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _paperRiseCtrl,
        curve: const Interval(0.0, 0.85, curve: Curves.easeOutCubic),
      ),
    );

    _salutationCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 450),
    );
    _salutationReveal = CurvedAnimation(
        parent: _salutationCtrl, curve: Curves.easeOut);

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
      vsync: this, duration: const Duration(milliseconds: 2000),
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

    await Future.delayed(const Duration(milliseconds: 140));
    if (mounted) _salutationCtrl.forward();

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

  void _handleViewProfile() {
    HapticFeedback.selectionClick();
    
    // Call custom callback if provided
    if (widget.onViewProfile != null) {
      widget.onViewProfile!.call();
      return;
    }

    // Fallback: Build profile and automatically navigate to profile preview screen
    final userProfile = AmityProfile(
      id: widget.request.senderId,
      uid: widget.request.senderId,
      name: widget.request.senderName,
      imageUrl: widget.request.senderAvatarUrl ??
          'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
      bio: 'Sent you a handwritten organic Khat 💌',
      branch: 'Amity University',
      year: 'Active Member',
      interests: const ['Campus', 'Letters', 'Music'],
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ProfilePreviewScreen(profile: userProfile),
      ),
    );
  }

  @override
  void dispose() {
    _breatheCtrl.dispose();
    _sealFadeCtrl.dispose();
    _flapCtrl.dispose();
    _glowBoostCtrl.dispose();
    _paperRiseCtrl.dispose();
    _salutationCtrl.dispose();
    _fieldCtrl.dispose();
    _glowCtrl.dispose();
    _shimmerCtrl.dispose();
    _buttonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq        = MediaQuery.of(context);
    final isCompact = mq.size.height < 720;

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
                        ? Center(
                            child: SingleChildScrollView(
                              physics: const NeverScrollableScrollPhysics(),
                              child: _SealedState(
                                phase:       _phase,
                                request:     widget.request,
                                breathe:     _breatheCtrl,
                                flapAnim:    _flapAnim,
                                sealAnim:    _sealFadeAnim,
                                shimmer:     _shimmerAnim,
                                onTap:       _openEnvelope,
                              ),
                            ),
                          )
                        : _OpenState(
                            request:          widget.request,
                            recipientName:    widget.recipientName,
                            isCompact:        isCompact,
                            paperSlide:       _paperSlide,
                            paperFade:        _paperFade,
                            paperScale:       _paperScale,
                            salutationReveal: _salutationReveal,
                            fieldReveal:      _fieldReveal,
                            buttonAnim:       _buttonAnim,
                            onAccept:         _handleAccept,
                            onIgnore:         _handleIgnore,
                            onViewProfile:    _handleViewProfile,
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
// HEADER (BACK BUTTON)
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
                color: Colors.white.withValues(alpha: 0.07),
                border: Border.all(
                    color: Colors.white.withValues(alpha: 0.13), width: 1),
              ),
              child: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white70, size: 15),
            ),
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedOpacity(
          opacity:  isOpening ? 0.0 : 1.0,
          duration: const Duration(milliseconds: 320),
          child: _SenderPreview(request: request),
        ),
        const SizedBox(height: 24),
        GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedBuilder(
            animation: Listenable.merge([breathe, flapAnim]),
            builder: (_, __) {
              final b      = breathe.value;
              final floatY = -9.0 * b;
              final rotate = 0.02 * math.sin(b * math.pi);
              final scale  = 1.0 + 0.01 * math.sin(b * math.pi);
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
        const SizedBox(height: 32),
        AnimatedOpacity(
          opacity:  isOpening ? 0.0 : 1.0,
          duration: const Duration(milliseconds: 280),
          child: Column(
            children: [
              Text('Tap seal to open',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                    color: Colors.white.withValues(alpha: 0.45),
                    letterSpacing: 1.4,
                  )),
              const SizedBox(height: 10),
              _OrnamentalRule(),
            ],
          ),
        ),
      ],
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
            foregroundImage: hasPhoto ? NetworkImage(url) : null,
            child: hasPhoto 
                ? null 
                : Text(
                    request.senderName.isNotEmpty ? request.senderName[0].toUpperCase() : '?',
                    style: GoogleFonts.cinzel(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: _K.goldLight,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 14),
        Text(request.senderName,
            style: GoogleFonts.cinzel(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              letterSpacing: 1.2,
            )),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.mail_outline_rounded, size: 12,
                color: _K.roseMid.withValues(alpha: 0.75)),
            const SizedBox(width: 5),
            Text('wrote you a Khat',
                style: GoogleFonts.playfairDisplay(
                    fontSize: 14,
                    color: Colors.white60,
                    fontStyle: FontStyle.italic)),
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
  final String                recipientName;
  final bool                  isCompact;
  final Animation<double>     paperSlide;
  final Animation<double>     paperFade;
  final Animation<double>     paperScale;
  final Animation<double>     salutationReveal;
  final Animation<double>     fieldReveal;
  final Animation<double>     buttonAnim;
  final VoidCallback          onAccept;
  final VoidCallback          onIgnore;
  final VoidCallback          onViewProfile;

  const _OpenState({
    required this.request,
    required this.recipientName,
    required this.isCompact,
    required this.paperSlide,
    required this.paperFade,
    required this.paperScale,
    required this.salutationReveal,
    required this.fieldReveal,
    required this.buttonAnim,
    required this.onAccept,
    required this.onIgnore,
    required this.onViewProfile,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([paperSlide, paperFade, buttonAnim]),
      builder: (context, _) {
        return Column(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: FadeTransition(
                    opacity: paperFade,
                    child: Transform.translate(
                      offset: Offset(0, paperSlide.value),
                      child: Transform.scale(
                        scale: paperScale.value,
                        child: _LuxuryPaper(
                          request:          request,
                          recipientName:    recipientName,
                          isCompact:        isCompact,
                          salutationReveal: salutationReveal,
                          fieldReveal:      fieldReveal,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: Offset(0, 24.0 * (1.0 - buttonAnim.value)),
              child: Opacity(
                opacity: buttonAnim.value,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    24,
                    isCompact ? 4  : 8,
                    24,
                    isCompact ? 10 : 16,
                  ),
                  child: _ActionButtons(
                    onAccept:      onAccept,
                    onIgnore:      onIgnore,
                    onViewProfile: onViewProfile,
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
// LUXURY PAPER (MATCHED TO COMPOSE VIEW AND WRITTEN STRUCTURE)
// ─────────────────────────────────────────────────────────────────────────────

class _LuxuryPaper extends StatelessWidget {
  final KhatRequest           request;
  final String                recipientName;
  final bool                  isCompact;
  final Animation<double>     salutationReveal;
  final Animation<double>     fieldReveal;

  const _LuxuryPaper({
    required this.request,
    required this.recipientName,
    required this.isCompact,
    required this.salutationReveal,
    required this.fieldReveal,
  });

  @override
  Widget build(BuildContext context) {
    final double hPad = isCompact ? 20.0 : 24.0;
    final double vPad = isCompact ? 10.0 : 14.0;

    return Container(
      width: 310.0,
      height: isCompact ? 320.0 : 365.0,
      margin: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
      decoration: const BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 20,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipPath(
        clipper: _TornPaperClipper(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const _PaperTextureSurface(),
            Positioned.fill(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(26, 36, 26, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FadeTransition(
                      opacity: salutationReveal,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.08),
                          end:   Offset.zero,
                        ).animate(salutationReveal),
                        child: Text(
                          'Hey $recipientName,',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: isCompact ? 19 : 21,
                            fontWeight: FontWeight.bold,
                            color: _K.charcoalInk,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FadeTransition(
                      opacity: fieldReveal,
                      child: Text(
                        request.message,
                        style: GoogleFonts.playfairDisplay(
                          fontSize: isCompact ? 15.5 : 17,
                          height: 1.45,
                          color: _K.charcoalInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                    FadeTransition(
                      opacity: fieldReveal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'With warmth,',
                                  style: GoogleFonts.playfairDisplay(
                                    fontSize: isCompact ? 12 : 13,
                                    fontStyle: FontStyle.italic,
                                    color: _K.charcoalInk.withValues(alpha: 0.6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            _timeAgo(request.sentAt),
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                              color: _K.charcoalInk.withValues(alpha: 0.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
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
    const double envW = 320.0;
    const double envH = 210.0;
    const double flapH = 100.0;

    return SizedBox(
      width: envW, height: envH + flapH,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(bottom: 0, left: 0, right: 0,
              child: _EnvelopeBaseContainer(width: envW, height: envH)),
          Positioned(
            bottom: envH - 2, left: 0, right: 0,
            child: _EnvelopeArticulatedFlap(
              width: envW,
              flapH: flapH,
              progress: flapProgress,
            ),
          ),
          Positioned(bottom: 0, left: 0, right: 0,
              child: _EnvelopeFrontPocketOverlay(width: envW, height: envH, frontPocket: true)),
          Positioned(
            bottom: envH * 0.5 - 27, left: envW / 2 - 27,
            child: Opacity(
              opacity: sealOpacity.clamp(0.0, 1.0),
              child: _WaxSeal(shimmer: shimmer),
            ),
          ),
        ],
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
            color: Color(0x33000000),
            blurRadius: 20,
            offset: Offset(0, 10),
          ),
        ],
      ),
    );
  }
}

class _EnvelopeFrontPocketOverlay extends StatelessWidget {
  final double width, height;
  final bool frontPocket;
  const _EnvelopeFrontPocketOverlay({required this.width, required this.height, this.frontPocket = true});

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

// ─────────────────────────────────────────────────────────────────────────────
// ROYAL HEART WAX SEAL
// ─────────────────────────────────────────────────────────────────────────────

class _WaxSeal extends StatelessWidget {
  final Animation<double> shimmer;
  const _WaxSeal({required this.shimmer});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: shimmer,
      builder: (_, __) {
        return CustomPaint(
          size: const Size(54, 52),
          painter: _HeartWaxSealPainter(shimmer.value),
        );
      },
    );
  }
}

class _HeartWaxSealPainter extends CustomPainter {
  final double t;
  _HeartWaxSealPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    Path calculateHeartPath(Rect rect) {
      final double width = rect.width;
      final double height = rect.height;
      final double left = rect.left;
      final double top = rect.top;

      final path = Path();
      path.moveTo(left + width / 2, top + height * 0.23);
      path.cubicTo(left + width * 0.12, top - height * 0.02, left, top + height * 0.38, left + width / 2, top + height * 0.92);
      path.cubicTo(left + width, top + height * 0.38, left + width * 0.88, top - height * 0.02, left + width / 2, top + height * 0.23);
      path.close();
      return path;
    }

    final shadowPaint = Paint()
      ..color = _K.waxShadow.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawPath(calculateHeartPath(const Offset(0, 3.5) & size), shadowPaint);

    final basePaint = Paint()
      ..shader = RadialGradient(
        center: Alignment(-0.15 + 0.05 * t, -0.2 + 0.05 * t),
        radius: 0.8,
        colors: [
          Color.lerp(_K.wax0, _K.wax1, t)!,
          _K.wax2,
          _K.waxShadow,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(calculateHeartPath(Offset.zero & size), basePaint);

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF37B92), Color(0xFF630B19)],
      ).createShader(Offset.zero & size);
    canvas.drawPath(calculateHeartPath(Rect.fromLTWH(3.5, 3.5, w - 7, h - 7)), rimPaint);

    final detailPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0x88FF99AC);
    canvas.drawPath(calculateHeartPath(Rect.fromLTWH(8, 8, w - 16, h - 16)), detailPaint);
    
    final centerStampPaint = Paint()
      ..color = const Color(0x3A000000)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w / 2, h * 0.44), 2.5, centerStampPaint);
  }

  @override
  bool shouldRepaint(_HeartWaxSealPainter oldDelegate) => oldDelegate.t != t;
}

// ─────────────────────────────────────────────────────────────────────────────
// LUXURY IVORY PAPER SURFACE TEXTURE
// ─────────────────────────────────────────────────────────────────────────────

class _PaperTextureSurface extends StatelessWidget {
  const _PaperTextureSurface();
  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(painter: _PaperTexturePainter()));
}

class _PaperTexturePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final rect = Offset.zero & s;
    
    final paperPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0xFFFAF7F0), Color(0xFFF4EFE3)],
      ).createShader(rect);
    canvas.drawRect(rect, paperPaint);

    final burnPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center, radius: 0.95,
        colors: [Colors.transparent, const Color(0x025C4030), const Color(0x123A2010)],
        stops: const [0.55, 0.85, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, burnPaint);
  }
  @override
  bool shouldRepaint(_PaperTexturePainter o) => false;
}

// ─────────────────────────────────────────────────────────────────────────────
// PREMIUM MATCHED TORN PAPER CLIPPER
// ─────────────────────────────────────────────────────────────────────────────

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

// ─────────────────────────────────────────────────────────────────────────────
// ACCENT RULES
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
// ACTION BUTTONS
// ─────────────────────────────────────────────────────────────────────────────

class _ActionButtons extends StatefulWidget {
  final VoidCallback onAccept;
  final VoidCallback onIgnore;
  final VoidCallback onViewProfile;
  const _ActionButtons({
    required this.onAccept,
    required this.onIgnore,
    required this.onViewProfile,
  });

  @override
  State<_ActionButtons> createState() => _ActionButtonsState();
}

class _ActionButtonsState extends State<_ActionButtons>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressCtrl;
  late final Animation<double>   _pressScale;
  bool _profileDown = false;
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
              height: 54,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [Color(0xFFE8609A), Color(0xFFAA60D4)],
                ),
                boxShadow: [
                  BoxShadow(color: _K.rose.withValues(alpha: 0.45),
                      blurRadius: 20, offset: const Offset(0, 6)),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.favorite_rounded, size: 15, color: Colors.white),
                  const SizedBox(width: 9),
                  Text('Open Conversation',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 15.5, fontWeight: FontWeight.bold,
                        letterSpacing: 0.2, color: Colors.white,
                      )),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        GestureDetector(
          onTapDown: (_) => setState(() => _profileDown = true),
          onTapUp: (_) {
            setState(() => _profileDown = false);
            widget.onViewProfile();
          },
          onTapCancel: () => setState(() => _profileDown = false),
          child: AnimatedScale(
            scale: _profileDown ? 0.97 : 1.0,
            duration: const Duration(milliseconds: 110),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 20),
              child: Text(
                'View Sender Profile',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: _K.roseMid,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 2),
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
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 20),
              child: Text(
                'Ignore',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.38),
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