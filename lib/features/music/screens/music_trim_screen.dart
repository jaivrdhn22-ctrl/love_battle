import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/theme/theme.dart';
import '../controllers/trim_audio_controller.dart';
import '../widgets/music_loading_experience.dart';
import '../widgets/segment_timeline_selector.dart';
import '../data/services/music_api_service.dart';
import '../data/models/music_package_model.dart';
import '../../profile/models/profile_model.dart' as profile_model;
import '../../../shared/services/user_service.dart';

/// Premium music trim screen for selecting 15-second segment.
/// 
/// Features:
/// - Slider for start position (0 to preview length - 15 sec)
/// - Preview selected segment using TrimAudioController
/// - Confirm to save to profile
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
  final int totalDurationMs;

  @override
  State<MusicTrimScreen> createState() => _MusicTrimScreenState();
}

class _MusicTrimScreenState extends State<MusicTrimScreen> {
  late final TrimAudioController _trimController;
  final UserService _userService = UserService();
  
  MusicPackage? _package;
  Duration? _totalDuration;
  int _startMs = 0;
  static const int _segmentDurationMs = 15000;
  bool _isPlaying = false;
  bool _isSaving = false;
  bool _isPlayPressed = false;

  @override
  void initState() {
    super.initState();
    _trimController = TrimAudioController();
    _loadPackage();
  }

  Future<void> _loadPackage() async {
    final package = await MusicApiService.prepareTrack(widget.trackId);
    if (package == null) return;

    _package = package;
    await _trimController.load(package);

    setState(() {
      _totalDuration = Duration(milliseconds: package.durationMs);
    });
  }

  Future<void> _playPreview() async {
    if (_totalDuration == null) return;

    await _trimController.playSegment(
      startMs: _startMs,
      durationMs: _segmentDurationMs,
    );
    
    setState(() {
      _isPlaying = true;
    });
  }

  void _stopPreview() {
    _trimController.stop();
    setState(() {
      _isPlaying = false;
    });
  }

  void _onStartPositionChanged(int newStartMs) {
    setState(() {
      _startMs = newStartMs;
    });

    if (_isPlaying) {
      _trimController.playSegment(
        startMs: _startMs,
        durationMs: _segmentDurationMs,
      );
    }
  }

  Future<void> _confirmSelection() async {
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
    });

    _stopPreview();

    try {
      // Use profile_model.ProfileMusic for UserService
      final profileMusic = profile_model.ProfileMusic(
        trackId: widget.trackId,
        title: widget.title,
        artist: widget.artist,
        previewUrl: '', // not used in YouTube system
        imageUrl: widget.imageUrl.isNotEmpty ? widget.imageUrl : null,
        startMs: _startMs,
        durationMs: _segmentDurationMs,
        addedAt: DateTime.now(),
      );

      await _userService.updateProfileMusic(profileMusic);

      if (mounted) {
        AppNavigator.pop(context, true); // Return success
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Music saved to profile'),
            backgroundColor: AppThemeKit.rosePink,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save: ${e.toString()}'),
            backgroundColor: AppThemeKit.error,
          ),
        );
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  String _formatDuration(int milliseconds) {
    final seconds = (milliseconds / 1000).floor();
    final minutes = (seconds / 60).floor();
    final remainingSeconds = seconds % 60;
    return '${minutes}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _trimController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceLayer = isDark
        ? colorScheme.surface.withOpacity(0.75)
        : colorScheme.surface;
    final backgroundGradient = LinearGradient(
      colors: [
        colorScheme.background,
        colorScheme.surface.withOpacity(0.6),
      ],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    );
    final bannerGradient = LinearGradient(
      colors: [
        Color.alphaBlend(
          AppThemeKit.rosePink.withOpacity(isDark ? 0.22 : 0.15),
          surfaceLayer,
        ),
        Color.alphaBlend(
          AppThemeKit.rosePink.withOpacity(isDark ? 0.14 : 0.08),
          colorScheme.surface,
        ),
      ],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    );

    // Show loading indicator if duration not loaded yet
    if (_totalDuration == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            'Select Segment',
            style: AppThemeKit.headlineSmall(context).copyWith(
              color: colorScheme.onSurface,
            ),
          ),
          backgroundColor: colorScheme.surface,
          elevation: 0,
          iconTheme: IconThemeData(color: colorScheme.onSurface),
        ),
        body: Container(
          decoration: BoxDecoration(gradient: backgroundGradient),
          child: const Center(
            child: MusicLoadingExperience(),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          'Select Segment',
          style: AppThemeKit.headlineSmall(context).copyWith(
            color: colorScheme.onSurface,
          ),
        ),
        backgroundColor: colorScheme.surface,
        elevation: 0,
        iconTheme: IconThemeData(color: colorScheme.onSurface),
      ),
      body: Container(
        decoration: BoxDecoration(gradient: backgroundGradient),
        child: Column(
          children: [
                // Track info card
                Container(
                  margin: const EdgeInsets.fromLTRB(AppUI.lg, AppUI.lg, AppUI.lg, AppUI.md),
                  padding: const EdgeInsets.all(AppUI.xl),
                  decoration: BoxDecoration(
                    color: surfaceLayer,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: colorScheme.outlineVariant.withOpacity(0.55),
                      width: 0.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: colorScheme.shadow.withOpacity(isDark ? 0.28 : 0.1),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Album image
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppUI.r12),
                        child: widget.imageUrl.isNotEmpty
                            ? Image.network(
                                widget.imageUrl,
                                width: 80,
                                height: 80,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  width: 80,
                                  height: 80,
                                  color: colorScheme.surfaceContainerHighest,
                                  child: Icon(
                                    Icons.music_note_rounded,
                                    color: colorScheme.onSurfaceVariant,
                                    size: 40,
                                  ),
                                ),
                              )
                            : Container(
                                width: 80,
                                height: 80,
                                color: colorScheme.surfaceContainerHighest,
                                child: Icon(
                                  Icons.music_note_rounded,
                                  color: colorScheme.onSurfaceVariant,
                                  size: 40,
                                ),
                              ),
                      ),
                      const SizedBox(width: AppUI.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              style: AppThemeKit.headlineSmall(context).copyWith(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              widget.artist,
                              style: AppThemeKit.bodySmall(context).copyWith(
                                color: colorScheme.onSurfaceVariant.withOpacity(0.78),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Segment info
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppUI.lg),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    decoration: BoxDecoration(
                      gradient: bannerGradient,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: AppThemeKit.rosePink.withOpacity(0.2),
                        width: 0.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppThemeKit.rosePink.withOpacity(isDark ? 0.18 : 0.1),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.timer_rounded,
                          size: 20,
                          color: AppThemeKit.rosePink,
                        ),
                        const SizedBox(width: AppUI.xs),
                        Text(
                          'Select 15-second segment',
                          style: AppThemeKit.bodyMedium(context).copyWith(
                            color: AppThemeKit.rosePink,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Waveform timeline selector section
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppUI.lg),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Start time
                        Text(
                          'Start: ${_formatDuration(_startMs)}',
                          style: AppThemeKit.bodyLarge(context).copyWith(
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Segment Timeline Selector
                        Container(
                          decoration: BoxDecoration(
                            color: isDark
                                ? colorScheme.surfaceContainerHigh.withOpacity(0.52)
                                : colorScheme.surface,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: AppThemeKit.rosePink.withOpacity(0.12),
                              width: 0.8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppThemeKit.rosePink.withOpacity(0.07),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: Stack(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppUI.md,
                                    vertical: AppUI.lg,
                                  ),
                                  child: SegmentTimelineSelector(
                                    totalDuration: _totalDuration!,
                                    segmentDurationMs: _segmentDurationMs,
                                    startMs: _startMs,
                                    isPlaying: _isPlaying,
                                    onChanged: _onStartPositionChanged,
                                  ),
                                ),
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Align(
                                            alignment: Alignment.centerLeft,
                                            child: Container(
                                              width: 48,
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [
                                                    colorScheme.surface.withOpacity(isDark ? 0.58 : 0.24),
                                                    Colors.transparent,
                                                  ],
                                                  begin: Alignment.centerLeft,
                                                  end: Alignment.centerRight,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: Align(
                                            alignment: Alignment.centerRight,
                                            child: Container(
                                              width: 48,
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [
                                                    Colors.transparent,
                                                    colorScheme.surface.withOpacity(isDark ? 0.58 : 0.24),
                                                  ],
                                                  begin: Alignment.centerLeft,
                                                  end: Alignment.centerRight,
                                                ),
                                              ),
                                            ),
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

                        const SizedBox(height: 16),

                        // Duration info
                        Text(
                          'Segment: ${_formatDuration(_startMs)} - ${_formatDuration(_startMs + _segmentDurationMs)}',
                          style: AppThemeKit.bodySmall(context).copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),

                        const SizedBox(height: 32),

                        // Preview button
                        GestureDetector(
                          onTapDown: (_) => setState(() => _isPlayPressed = true),
                          onTapUp: (_) => setState(() => _isPlayPressed = false),
                          onTapCancel: () => setState(() => _isPlayPressed = false),
                          onTap: () async {
                            HapticFeedback.lightImpact();
                            if (_isPlaying) {
                              _stopPreview();
                            } else {
                              await _playPreview();
                            }
                          },
                          child: AnimatedScale(
                            scale: _isPlayPressed ? 0.95 : 1,
                            duration: const Duration(milliseconds: 140),
                            curve: Curves.easeOutCubic,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: 92,
                              height: 92,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [
                                    AppThemeKit.rosePink,
                                    AppThemeKit.rosePink.withOpacity(0.88),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppThemeKit.rosePink.withOpacity(0.34),
                                    blurRadius: 28,
                                    offset: const Offset(0, 12),
                                  ),
                                  BoxShadow(
                                    color: colorScheme.shadow.withOpacity(0.2),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Icon(
                                _isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: AppThemeKit.onPrimary,
                                size: 38,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Confirm button
                Container(
                  padding: const EdgeInsets.all(AppUI.md),
                  decoration: BoxDecoration(
                    color: surfaceLayer.withOpacity(isDark ? 0.92 : 0.96),
                    boxShadow: [
                      BoxShadow(
                        color: AppThemeKit.rosePink.withOpacity(0.09),
                        blurRadius: 20,
                        offset: const Offset(0, -8),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    child: SizedBox(
                      width: double.infinity,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        height: 58,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppThemeKit.rosePink,
                              Color.alphaBlend(
                                AppThemeKit.rosePink.withOpacity(0.7),
                                colorScheme.surfaceBright,
                              ),
                            ],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: AppThemeKit.rosePink.withOpacity(0.26),
                              blurRadius: 22,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: _isSaving
                              ? null
                              : () async {
                                  HapticFeedback.mediumImpact();
                                  await _confirmSelection();
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            foregroundColor: AppThemeKit.onPrimary,
                            disabledBackgroundColor: Colors.transparent,
                            disabledForegroundColor:
                                AppThemeKit.onPrimary.withOpacity(0.85),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            elevation: 0,
                          ),
                          child: _isSaving
                              ? SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      AppThemeKit.onPrimary,
                                    ),
                                  ),
                              )
                              : Text(
                                  'Confirm Selection',
                                  style: AppThemeKit.bodyLarge(context).copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppThemeKit.onPrimary,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
      ),
    );
  }
}

