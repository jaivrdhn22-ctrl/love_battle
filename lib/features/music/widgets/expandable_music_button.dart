import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../controllers/global_audio_controller.dart';
import '../data/models/profile_music_model.dart';
import 'music_equalizer.dart';

// ─────────────────────────────────────────────────────────────────────────────
// ExpandableMusicButton
//
// Floating music indicator for the Discover screen.
//
// Collapsed  →  44×44 circular volume icon
// Expanded   →  🔊 Song Title — Artist  (44×220 pill)
//
// The button expands when [showMusic] is called and auto-collapses after 2 s.
// It is purely a UI component and never modifies audio playback.
//
// Usage:
//   final _musicButtonKey = GlobalKey<ExpandableMusicButtonState>();
//
//   Stack(children: [
//     YourContent(),
//     ExpandableMusicButton(key: _musicButtonKey),
//   ])
//
//   // Trigger from outside:
//   _musicButtonKey.currentState?.showMusic(music);
// ─────────────────────────────────────────────────────────────────────────────

class ExpandableMusicButton extends StatefulWidget {
  const ExpandableMusicButton({super.key, this.inline = false});

  /// When true, the button is not wrapped in [Positioned] and can be placed
  /// inside a Row (e.g. on the Discover profile card subtitle line).
  final bool inline;

  @override
  State<ExpandableMusicButton> createState() => ExpandableMusicButtonState();
}

class ExpandableMusicButtonState extends State<ExpandableMusicButton>
    with SingleTickerProviderStateMixin {

  // ── Constants ──────────────────────────────────────────────────────────────

  static const double _collapsedSize   = 44.0;
  static const double _expandedWidth   = 220.0;
  static const double _expandThreshold = _collapsedSize + 10.0;

  static const Duration _animationDuration = Duration(milliseconds: 300);
  static const Duration _autoCollapseDelay = Duration(seconds: 2);
  static const Curve    _animationCurve    = Curves.easeOutCubic;

  // ── Animation ──────────────────────────────────────────────────────────────

  late final AnimationController _controller;
  late final Animation<double>   _widthAnim;
  late final Animation<double>   _textOpacityAnim;

  // ── State ──────────────────────────────────────────────────────────────────

  ProfileMusic? _currentMusic;
  Timer?             _collapseTimer;
  bool               _isMuted = false;
  bool               _previousMuted = false;

  double _idleOpacity = 1.0;
  Timer? _fadeTimer;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: _animationDuration,
    );

    // 44 → 220 px with easeOutCubic
    _widthAnim = Tween<double>(
      begin: _collapsedSize,
      end:   _expandedWidth,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve:  _animationCurve,
    ));

    // Text fades in only after 30 % of the expansion is complete
    _textOpacityAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve:  const Interval(0.3, 1.0, curve: Curves.easeIn),
      ),
    );

    // Sync the current mute state and subscribe to future changes
    _isMuted = GlobalAudioController().isMuted.value;
    _previousMuted = _isMuted;
    GlobalAudioController().isMuted.addListener(_onMuteChanged);
  }

  @override
  void dispose() {
    _collapseTimer?.cancel();
    _fadeTimer?.cancel();
    GlobalAudioController().isMuted.removeListener(_onMuteChanged);
    _controller.dispose();
    super.dispose();
  }

  // ── Listeners ──────────────────────────────────────────────────────────────

  /// Rebuilds only the icon — no layout recalculation required.
  /// Triggers music animation when unmuting if music is currently playing.
  void _onMuteChanged() {
    if (!mounted) return;
    
    final newMutedState = GlobalAudioController().isMuted.value;
    final wasMuted = _previousMuted;
    final isNowUnmuted = wasMuted && !newMutedState;
    
    setState(() {
      _isMuted = newMutedState;
      _previousMuted = newMutedState;
    });
    
    // Trigger animation when unmuting if there's current music
    // Guard: prevent duplicate triggers from rebuilds by using post-frame callback
    // (showMusic is safe to call even if already expanded - it will restart animation)
    if (isNowUnmuted && _currentMusic != null) {
      // Use post-frame callback to avoid triggering during build and prevent spam
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _currentMusic != null && !_isMuted) {
          // Double-check mute state in callback to ensure we're still unmuted
          showMusic(_currentMusic!);
        }
      });
    }
  }

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Expands the button to display [music] info, then auto-collapses after 2 s.
  ///
  /// Safe to call repeatedly — any in-flight collapse timer is cancelled first.
  void showMusic(ProfileMusic music) {
    if (!mounted) return;

    _collapseTimer?.cancel();
    _fadeTimer?.cancel();
    _idleOpacity = 1.0;

    setState(() => _currentMusic = music);

    // Restart from 0 so rapid profile swipes always produce a clean expansion
    _controller.forward(from: 0);

    _collapseTimer = Timer(_autoCollapseDelay, () {
      if (mounted) _controller.reverse();
    });

    _fadeTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _idleOpacity = 0.55;
        });
      }
    });
  }

  // ── Interaction ────────────────────────────────────────────────────────────

  void _onTap() {
    setState(() {
      _idleOpacity = 1.0;
    });
    GlobalAudioController().toggleMute();
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (widget.inline) {
      return _buildPill();
    }
    return Positioned(
      bottom: 70,
      right:  18,
      child:  _buildPill(),
    );
  }

  // AnimatedBuilder constrains redraws to this subtree only — zero impact on
  // the Discover screen's widget tree above this node.
  Widget _buildPill() {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return GestureDetector(
          onTap: _onTap,
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            width:  _widthAnim.value,
            height: _collapsedSize,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 400),
              opacity: _idleOpacity,
              child: _buildGlass(
                child: _widthAnim.value > _expandThreshold
                    ? _buildExpandedContent()
                    : _buildIndicator(iconSize: 22),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Glassmorphism container shared by both collapsed and expanded states.
  Widget _buildGlass({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          decoration: BoxDecoration(
            color:        Colors.black.withOpacity(0.35),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: Colors.white.withOpacity(0.2),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  // ── Content builders ───────────────────────────────────────────────────────

  Widget _buildIndicator({required double iconSize}) {
    if (_isMuted) {
      return Center(
        child: Icon(
          Icons.volume_off,
          color: Colors.white,
          size: iconSize,
        ),
      );
    }

    if (_currentMusic != null) {
      return const Center(child: MusicEqualizer());
    }

    return Center(
      child: Icon(
        Icons.volume_up,
        color: Colors.white,
        size: iconSize,
      ),
    );
  }

  /// Expanded layout: icon + faded-in "Title — Artist" text.
  ///
  /// Falls back to the collapsed icon when no music has been set yet.
  Widget _buildExpandedContent() {
    if (_currentMusic == null) return _buildIndicator(iconSize: 24);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildIndicator(iconSize: 18),
          const SizedBox(width: 8),

          // Flexible prevents overflow for long titles; ellipsis handles clipping
          Flexible(
            child: Opacity(
              opacity: _textOpacityAnim.value,
              child: RichText(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                text: TextSpan(
                  children: [
                    TextSpan(
                      text:  '${_currentMusic!.title} \u2014 ',
                      style: const TextStyle(
                        color:      Colors.white,
                        fontSize:   13,
                        fontWeight: FontWeight.w600,
                        height:     1.2,
                      ),
                    ),
                    TextSpan(
                      text:  _currentMusic!.artist,
                      style: TextStyle(
                        color:      Colors.white.withOpacity(0.7),
                        fontSize:   12,
                        fontWeight: FontWeight.normal,
                        height:     1.2,
                      ),
                    ),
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