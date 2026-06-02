import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import '../../../core/theme/theme.dart';
import '../controllers/trim_audio_controller.dart';
import '../widgets/music_loading_experience.dart';
import '../widgets/cinematic_scrubber.dart';       // ← new widget above
import '../data/services/music_api_service.dart';
import '../data/models/music_package_model.dart';
import '../../profile/models/profile_model.dart' as profile_model;
import '../../../shared/services/user_service.dart';

const _kAccent = Color(0xFF7B5CFF);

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
    with SingleTickerProviderStateMixin {

  late final TrimAudioController _trimController;
  final UserService _userService = UserService();

  MusicPackage? _package;
  Duration?     _totalDuration;
  int           _startMs   = 0;
  static const  _segmentMs = 15000;
  bool          _isPlaying = false;
  bool          _isSaving  = false;

  late final AnimationController _entryCtrl;
  late final Animation<double>   _entryFade;
  late final Animation<Offset>   _entrySlide;

  @override
  void initState() {
    super.initState();
    _trimController = TrimAudioController();

    _entryCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 480));
    _entryFade  = CurvedAnimation(parent: _entryCtrl, curve: Curves.easeOut);
    _entrySlide = Tween<Offset>(
            begin: const Offset(0, 0.04), end: Offset.zero)
        .animate(CurvedAnimation(parent: _entryCtrl, curve: Curves.easeOutCubic));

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

    // ── Auto-play from the start ──────────────────────────────────────────
    await _playFrom(_startMs);
  }

  Future<void> _playFrom(int fromMs) async {
    if (_totalDuration == null) return;
    await _trimController.playSegment(startMs: fromMs, durationMs: _segmentMs);
    if (mounted) setState(() => _isPlaying = true);
  }

  void _stopPreview() {
    _trimController.stop();
    setState(() => _isPlaying = false);
  }

  void _togglePlay() {
    HapticFeedback.lightImpact();
    _isPlaying ? _stopPreview() : _playFrom(_startMs);
  }

  // Called on every drag update from the scrubber
  void _onStartPositionChanged(int newStartMs) {
    setState(() => _startMs = newStartMs);
    
  }
  Future<void> _onScrubEnd(int newStartMs) async {
    _startMs = newStartMs;

    await _playFrom(newStartMs);

    if (mounted) {
      setState(() => _isPlaying = true);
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
        AppNavigator.pop(context, {
          'startMs': _startMs,
          'durationMs': _segmentMs,
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Music added to your profile'),
          backgroundColor: _kAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not save: $e'),
          backgroundColor: AppThemeKit.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_totalDuration == null) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: MusicLoadingExperience()),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: FadeTransition(
        opacity: _entryFade,
        child: SlideTransition(
          position: _entrySlide,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _BlurredBackground(imageUrl: widget.imageUrl),
              // Dark scrim
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x99000000),
                      Color(0x22000000),
                      Color(0xDD000000),
                    ],
                    stops: [0.0, 0.40, 1.0],
                  ),
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    _buildTopBar(),
                    const Spacer(),
                    _buildAlbumArt(),
                    const SizedBox(height: 16),
                    _buildTrackInfo(),
                    const Spacer(),
                    _buildScrubberSection(),
                    const SizedBox(height: 20),
                    _buildActionRow(),
                    SizedBox(height: MediaQuery.of(context).padding.bottom + 16),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Top bar ────────────────────────────────────────────────────────────

  Widget _buildTopBar() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    child: Row(children: [
      IconButton(
        icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
        onPressed: () => Navigator.of(context).pop(),
      ),
      const Expanded(
        child: Text(
          'Select music clip',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
      ),
      const SizedBox(width: 48),
    ]),
  );

  // ─── Album art ──────────────────────────────────────────────────────────

  Widget _buildAlbumArt() => Container(
    width: 72, height: 72,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      boxShadow: const [
        BoxShadow(color: Color(0x55000000), blurRadius: 20, offset: Offset(0, 8)),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: widget.imageUrl.isNotEmpty
          ? Image.network(widget.imageUrl, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _artFallback())
          : _artFallback(),
    ),
  );

  Widget _artFallback() => Container(
    color: const Color(0xFF2A2A3E),
    child: const Icon(Icons.music_note_rounded, color: Colors.white38, size: 32),
  );

  // ─── Track info ─────────────────────────────────────────────────────────

  Widget _buildTrackInfo() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32),
    child: Column(children: [
      Text(
        widget.title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 4),
      Text(
        widget.artist,
        style: const TextStyle(
          color: Color(0x99FFFFFF),
          fontSize: 13,
          fontWeight: FontWeight.w400,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
      ),
    ]),
  );

  // ─── Scrubber + timestamps ───────────────────────────────────────────────

  Widget _buildScrubberSection() => Column(
    children: [
      // Timestamps
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _fmt(_startMs),
              style: const TextStyle(
                color: Color(0xCCFFFFFF), fontSize: 12,
                fontWeight: FontWeight.w500, letterSpacing: 0.4,
              ),
            ),
            Text(
              '15 sec clip',
              style: const TextStyle(
                color: Color(0x77FFFFFF), fontSize: 11,
                fontWeight: FontWeight.w400, letterSpacing: 0.5,
              ),
            ),
            Text(
              _fmt(_startMs + _segmentMs),
              style: const TextStyle(
                color: Color(0xCCFFFFFF), fontSize: 12,
                fontWeight: FontWeight.w500, letterSpacing: 0.4,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      // The waveform scrubber — edge-to-edge with horizontal padding
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: CinematicScrubber(
          totalDuration:     _totalDuration!,
          segmentDurationMs: _segmentMs,
          startMs:           _startMs,
          isPlaying:         _isPlaying,
          onChanged:         _onStartPositionChanged,
          onDragEnd: _onScrubEnd,
        ),
      ),
      const SizedBox(height: 8),
      // Drag hint
      const Text(
        'Drag to choose your moment',
        style: TextStyle(
          color: Color(0x55FFFFFF),
          fontSize: 11,
          fontWeight: FontWeight.w400,
          letterSpacing: 0.3,
        ),
      ),
    ],
  );

  // ─── Play + Done ─────────────────────────────────────────────────────────

  Widget _buildActionRow() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Row(children: [
      // Play / pause
      GestureDetector(
        onTap: _togglePlay,
        child: Container(
          width: 50, height: 50,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withOpacity(0.12),
            border: Border.all(color: Colors.white.withOpacity(0.22), width: 1),
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            transitionBuilder: (child, anim) =>
                ScaleTransition(scale: anim, child: child),
            child: Icon(
              _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              key: ValueKey(_isPlaying),
              color: Colors.white,
              size: 26,
            ),
          ),
        ),
      ),

      const SizedBox(width: 12),

      // Done
      Expanded(
        child: GestureDetector(
          onTap: _isSaving ? null : () {
            HapticFeedback.mediumImpact();
            _confirmSelection();
          },
          child: AnimatedOpacity(
            opacity: _isSaving ? 0.6 : 1.0,
            duration: const Duration(milliseconds: 150),
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                color: _kAccent,
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x447B5CFF),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Center(
                child: _isSaving
                    ? const SizedBox(
                        width: 20, height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                    : const Text(
                        'Done',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.1,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    ]),
  );
}

// ─── Blurred background ──────────────────────────────────────────────────────

class _BlurredBackground extends StatelessWidget {
  const _BlurredBackground({required this.imageUrl});
  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) return Container(color: const Color(0xFF0D0D1A));
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 52, sigmaY: 52),
      child: Transform.scale(
        scale: 1.2,
        child: Image.network(
          imageUrl, fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(color: const Color(0xFF0D0D1A)),
        ),
      ),
    );
  }
}