import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import '../../../core/theme/theme.dart';
import '../controllers/trim_audio_controller.dart';
import '../widgets/music_loading_experience.dart';
import '../widgets/cinematic_scrubber.dart';
import '../data/services/music_api_service.dart';
import '../data/models/music_package_model.dart';
import '../../profile/models/profile_model.dart' as profile_model;
import '../../../shared/services/user_service.dart';

// ─── Colour tokens (scoped to this file) ────────────────────────────────────

class _C {
  static const pink       = Color(0xFFFF5F8F);
  static const pinkSoft   = Color(0xFFFF8AB0);
  static const lavender   = Color(0xFFB57BFF);
  static const violet     = Color(0xFF8A5CFF);

  static const darkBg0    = Color(0xFF08091A);
  static const darkBg1    = Color(0xFF110E2E);
  static const darkBg2    = Color(0xFF0D0B1F);

  static const lightBg0   = Color(0xFFFFFAFC);
  static const lightBg1   = Color(0xFFF3EBFF);
  static const lightBg2   = Color(0xFFFDE8F2);
}

// ─── Screen ─────────────────────────────────────────────────────────────────

class MusicTrimScreen extends StatefulWidget {
  const MusicTrimScreen({
    super.key,
    required this.trackId,
    required this.title,
    required this.artist,
    required this.previewUrl,
    required this.imageUrl,
    required this.totalDurationMs,
  });

  final String trackId;
  final String title;
  final String artist;
  final String previewUrl;
  final String imageUrl;
  final int    totalDurationMs;

  @override
  State<MusicTrimScreen> createState() => _MusicTrimScreenState();
}

class _MusicTrimScreenState extends State<MusicTrimScreen>
    with TickerProviderStateMixin {

  // ── Logic (untouched) ─────────────────────────────────────────────────────

  late final TrimAudioController _trimController;
  final UserService _userService = UserService();

  MusicPackage? _package;
  Duration?     _totalDuration;
  int           _startMs          = 0;
  static const  _segmentMs        = 15000;
  bool          _isPlaying        = false;
  bool          _isSaving         = false;

  // ── Animation state ────────────────────────────────────────────────────────

  bool _isPlayPressed    = false;
  bool _isConfirmPressed = false;

  late final AnimationController _entryCtrl;
  late final AnimationController _breatheCtrl;
  late final AnimationController _pulseCtrl;
  late final AnimationController _ambientCtrl;

  late final Animation<double> _entryFade;
  late final Animation<Offset> _entrySlide;
  late final Animation<double> _breatheScale;
  late final Animation<double> _pulseScale;
  late final Animation<double> _ambientT;

  @override
  void initState() {
    super.initState();
    _trimController = TrimAudioController();

    // Entry — single forward play
    _entryCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 860));
    _entryFade = CurvedAnimation(
        parent: _entryCtrl,
        curve: const Interval(0.0, 0.75, curve: Curves.easeOutCubic));
    _entrySlide = Tween<Offset>(begin: const Offset(0, 0.055), end: Offset.zero)
        .animate(CurvedAnimation(parent: _entryCtrl, curve: Curves.easeOutCubic));

    // Card breathe — slow organic loop
    _breatheCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 3400))
      ..repeat(reverse: true);
    _breatheScale = Tween<double>(begin: 0.984, end: 1.016).animate(
        CurvedAnimation(parent: _breatheCtrl, curve: Curves.easeInOut));

    // Play-button pulse — only meaningful while playing
    _pulseCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1500))
      ..repeat(reverse: true);
    _pulseScale = Tween<double>(begin: 0.96, end: 1.04).animate(
        CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));

    // Ambient glow driver — governs banner, waveform, CTA
    _ambientCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2600))
      ..repeat(reverse: true);
    _ambientT = Tween<double>(begin: 0.38, end: 1.0).animate(
        CurvedAnimation(parent: _ambientCtrl, curve: Curves.easeInOut));

    _loadPackage();
  }

  Future<void> _loadPackage() async {
    final package = await MusicApiService.prepareTrack(widget.trackId);
    if (package == null) return;
    _package = package;
    await _trimController.load(package);
    if (!mounted) return;
    setState(() => _totalDuration = Duration(milliseconds: package.durationMs));
    _entryCtrl.forward();
  }

  Future<void> _playPreview() async {
    if (_totalDuration == null) return;
    await _trimController.playSegment(startMs: _startMs, durationMs: _segmentMs);
    setState(() => _isPlaying = true);
  }

  void _stopPreview() {
    _trimController.stop();
    setState(() => _isPlaying = false);
  }

  void _onStartPositionChanged(int newStartMs) {
    setState(() => _startMs = newStartMs);
    if (_isPlaying) {
      _trimController.playSegment(startMs: _startMs, durationMs: _segmentMs);
    }
  }

  Future<void> _confirmSelection() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    _stopPreview();
    try {
      final pm = profile_model.ProfileMusic(
        trackId:    widget.trackId,
        title:      widget.title,
        artist:     widget.artist,
        previewUrl: '',
        imageUrl:   widget.imageUrl.isNotEmpty ? widget.imageUrl : null,
        startMs:    _startMs,
        durationMs: _segmentMs,
        addedAt:    DateTime.now(),
      );
      await _userService.updateProfileMusic(pm);
      if (mounted) {
        AppNavigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Your vibe is set ✨'),
          backgroundColor: _C.pink,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not save: $e'),
          backgroundColor: AppThemeKit.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ));
        setState(() => _isSaving = false);
      }
    }
  }

  String _fmt(int ms) {
    final s = (ms / 1000).floor();
    return '${(s / 60).floor()}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _trimController.dispose();
    _entryCtrl.dispose();
    _breatheCtrl.dispose();
    _pulseCtrl.dispose();
    _ambientCtrl.dispose();
    super.dispose();
  }

  // ─── Build root ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs     = Theme.of(context).colorScheme;

    if (_totalDuration == null) {
      return _scaffold(isDark: isDark, cs: cs, child: const Center(child: MusicLoadingExperience()));
    }

    return _scaffold(
      isDark: isDark,
      cs: cs,
      child: FadeTransition(
        opacity: _entryFade,
        child: SlideTransition(
          position: _entrySlide,
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: 20),
                        _card(isDark, cs),
                        const SizedBox(height: 20),
                        _banner(isDark, cs),
                        const SizedBox(height: 32),
                        _timeDisplay(isDark, cs),
                        const SizedBox(height: 20),
                        _waveformLabel(cs),
                        const SizedBox(height: 22),
                        CinematicScrubber(
                          totalDuration:     _totalDuration!,
                          segmentDurationMs: _segmentMs,
                          startMs:           _startMs,
                          isPlaying:         _isPlaying,
                          onChanged:         _onStartPositionChanged,
                        ),
                        const SizedBox(height: 48),
                        _playButton(isDark),
                        const SizedBox(height: 12),
                        _playHint(cs),
                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
                _cta(isDark, cs),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Scaffold wrapper ───────────────────────────────────────────────────────

  Widget _scaffold({
    required bool isDark,
    required ColorScheme cs,
    required Widget child,
  }) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: _appBar(isDark, cs),
      body: _bg(isDark: isDark, child: child),
    );
  }

  Widget _bg({required bool isDark, required Widget child}) => Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: isDark
            ? [_C.darkBg0, _C.darkBg1, _C.darkBg2]
            : [_C.lightBg0, _C.lightBg1, _C.lightBg2],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.46, 1.0],
      ),
    ),
    child: child,
  );

  PreferredSizeWidget _appBar(bool isDark, ColorScheme cs) => AppBar(
    title: Text(
      'Select Your Vibe ✨',
      style: AppThemeKit.headlineSmall(context).copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: cs.onSurface,
      ),
    ),
    backgroundColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    iconTheme: IconThemeData(color: cs.onSurface),
    flexibleSpace: ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          color: isDark
              ? Colors.black.withOpacity(0.10)
              : Colors.white.withOpacity(0.52),
        ),
      ),
    ),
  );

  // ─── Music card ─────────────────────────────────────────────────────────────

  Widget _card(bool isDark, ColorScheme cs) => AnimatedBuilder(
    animation: _breatheScale,
    builder: (_, child) => Transform.scale(scale: _breatheScale.value, child: child),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withOpacity(0.055)
                : Colors.white.withOpacity(0.68),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: _C.lavender.withOpacity(isDark ? 0.13 : 0.16),
              width: 0.7,
            ),
            boxShadow: [
              BoxShadow(
                color: _C.violet.withOpacity(isDark ? 0.20 : 0.10),
                blurRadius: 52,
                spreadRadius: -8,
                offset: const Offset(0, 18),
              ),
              BoxShadow(
                color: _C.pink.withOpacity(isDark ? 0.09 : 0.06),
                blurRadius: 24,
                offset: const Offset(0, 6),
              ),
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.44 : 0.05),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(children: [
            _albumArt(),
            const SizedBox(width: 18),
            Expanded(child: _trackMeta(cs)),
          ]),
        ),
      ),
    ),
  );

  Widget _albumArt() => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(
          color: _C.violet.withOpacity(0.32),
          blurRadius: 26,
          spreadRadius: -3,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: Colors.black.withOpacity(0.22),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: widget.imageUrl.isNotEmpty
          ? Image.network(
              widget.imageUrl, width: 100, height: 100, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _artFallback())
          : _artFallback(),
    ),
  );

  Widget _artFallback() => Container(
    width: 100, height: 100,
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [_C.pinkSoft, _C.lavender],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    child: const Icon(Icons.music_note_rounded, color: Colors.white, size: 44),
  );

  Widget _trackMeta(ColorScheme cs) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        widget.title,
        style: AppThemeKit.headlineSmall(context).copyWith(
          fontSize: 17, fontWeight: FontWeight.w700,
          letterSpacing: -0.4, height: 1.25,
          color: cs.onSurface,
        ),
        maxLines: 2, overflow: TextOverflow.ellipsis,
      ),
      const SizedBox(height: 8),
      Text(
        widget.artist,
        style: AppThemeKit.bodySmall(context).copyWith(
          color: cs.onSurface.withOpacity(0.42),
          fontWeight: FontWeight.w500, letterSpacing: 0.1,
        ),
        maxLines: 1, overflow: TextOverflow.ellipsis,
      ),
    ],
  );

  // ─── Context banner ──────────────────────────────────────────────────────────

  Widget _banner(bool isDark, ColorScheme cs) => AnimatedBuilder(
    animation: _ambientT,
    builder: (_, child) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [_C.pink.withOpacity(0.11), _C.lavender.withOpacity(0.07)]
              : [_C.pink.withOpacity(0.08), _C.lavender.withOpacity(0.05)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(
          color: _C.lavender.withOpacity((isDark ? 0.18 : 0.13) * _ambientT.value),
          width: 0.7,
        ),
        boxShadow: [
          BoxShadow(
            color: _C.lavender.withOpacity(0.09 * _ambientT.value),
            blurRadius: 14, offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('♡', style: TextStyle(color: _C.pinkSoft, fontSize: 13)),
        const SizedBox(width: 8),
        Text(
          'Pick the part that feels like you',
          style: AppThemeKit.bodyMedium(context).copyWith(
            color: _C.lavender, fontWeight: FontWeight.w500,
            letterSpacing: 0.1, fontSize: 13,
          ),
        ),
      ],
    ),
  );

  // ─── Time display ────────────────────────────────────────────────────────────

  Widget _timeDisplay(bool isDark, ColorScheme cs) => Column(children: [
    Text(
      '${_fmt(_startMs)}  —  ${_fmt(_startMs + _segmentMs)}',
      style: AppThemeKit.headlineSmall(context).copyWith(
        fontSize: 26, fontWeight: FontWeight.w300,
        letterSpacing: 2.2,
        color: cs.onSurface.withOpacity(0.86),
        height: 1.0,
      ),
      textAlign: TextAlign.center,
    ),
    const SizedBox(height: 5),
    Text(
      '15 seconds · profile preview',
      style: AppThemeKit.bodySmall(context).copyWith(
        color: cs.onSurface.withOpacity(0.28),
        fontWeight: FontWeight.w400, letterSpacing: 0.8, fontSize: 11,
      ),
      textAlign: TextAlign.center,
    ),
  ]);

  // ─── Waveform section ────────────────────────────────────────────────────────

  Widget _waveformLabel(ColorScheme cs) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Container(width: 28, height: 0.5, color: _C.lavender.withOpacity(0.30)),
      const SizedBox(width: 10),
      Text(
        'Choose your moment',
        style: AppThemeKit.bodySmall(context).copyWith(
          color: cs.onSurface.withOpacity(0.34),
          fontWeight: FontWeight.w500,
          letterSpacing: 1.1, fontSize: 10.5,
        ),
      ),
      const SizedBox(width: 10),
      Container(width: 28, height: 0.5, color: _C.lavender.withOpacity(0.30)),
    ],
  );

  // ─── Play button ─────────────────────────────────────────────────────────────

  Widget _playButton(bool isDark) => GestureDetector(
    onTapDown:   (_) => setState(() => _isPlayPressed = true),
    onTapUp:     (_) => setState(() => _isPlayPressed = false),
    onTapCancel:  () => setState(() => _isPlayPressed = false),
    onTap: () async {
      HapticFeedback.lightImpact();
      _isPlaying ? _stopPreview() : await _playPreview();
    },
    child: AnimatedBuilder(
      animation: Listenable.merge([_pulseScale, _ambientT]),
      builder: (_, child) {
        final scale = _isPlayPressed
            ? 0.90
            : (_isPlaying ? _pulseScale.value : 1.0);
        return Transform.scale(
          scale: scale,
          child: Container(
            width: 90, height: 90,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [_C.pink, _C.lavender],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: _C.pink.withOpacity(0.50 * _ambientT.value),
                  blurRadius: 44, spreadRadius: -4,
                  offset: const Offset(0, 14),
                ),
                BoxShadow(
                  color: _C.lavender.withOpacity(0.26 * _ambientT.value),
                  blurRadius: 22, spreadRadius: -2,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.38 : 0.12),
                  blurRadius: 18, offset: const Offset(0, 8),
                ),
              ],
            ),
            child: child,
          ),
        );
      },
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        switchInCurve:  Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) =>
            ScaleTransition(scale: anim, child: child),
        child: Icon(
          _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          key: ValueKey(_isPlaying),
          color: Colors.white, size: 40,
        ),
      ),
    ),
  );

  Widget _playHint(ColorScheme cs) => Text(
    'This will play on your profile',
    style: AppThemeKit.bodySmall(context).copyWith(
      color: cs.onSurface.withOpacity(0.28),
      fontWeight: FontWeight.w400, fontSize: 12, letterSpacing: 0.2,
    ),
    textAlign: TextAlign.center,
  );

  // ─── CTA button ──────────────────────────────────────────────────────────────

  Widget _cta(bool isDark, ColorScheme cs) {
    final bottomPad = MediaQuery.of(context).padding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(24, 16, 24, 16 + bottomPad),
      child: GestureDetector(
        onTapDown:   (_) => setState(() => _isConfirmPressed = true),
        onTapUp:     (_) => setState(() => _isConfirmPressed = false),
        onTapCancel:  () => setState(() => _isConfirmPressed = false),
        onTap: _isSaving ? null : () async {
          HapticFeedback.mediumImpact();
          await _confirmSelection();
        },
        child: AnimatedScale(
          scale: _isConfirmPressed ? 0.97 : 1.0,
          duration: const Duration(milliseconds: 130),
          curve: Curves.easeOutCubic,
          child: AnimatedBuilder(
            animation: _ambientT,
            builder: (_, child) => Container(
              width: double.infinity, height: 62,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: _isSaving
                      ? [
                          _C.pink.withOpacity(0.50),
                          _C.lavender.withOpacity(0.50),
                          _C.violet.withOpacity(0.50),
                        ]
                      : [_C.pink, _C.lavender, _C.violet],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  stops: const [0.0, 0.50, 1.0],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: _isSaving ? [] : [
                  BoxShadow(
                    color: _C.pink.withOpacity(0.30 * _ambientT.value),
                    blurRadius: 28, spreadRadius: -4,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: _C.violet.withOpacity(0.18 * _ambientT.value),
                    blurRadius: 14, offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: child,
            ),
            child: Material(
              color: Colors.transparent,
              child: Center(
                child: _isSaving
                    ? const SizedBox(
                        height: 22, width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.0,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Text(
                        'Continue ✨',
                        style: AppThemeKit.bodyLarge(context).copyWith(
                          fontWeight: FontWeight.w700, color: Colors.white,
                          fontSize: 17, letterSpacing: 0.3,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}