import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../controllers/trim_audio_controller.dart';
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
        Navigator.of(context).pop(true); // Return success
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
    // Show loading indicator if duration not loaded yet
    if (_totalDuration == null) {
      return Scaffold(
        backgroundColor: context.colors.background,
        appBar: AppBar(
          title: Text(
            'Select Segment',
            style: AppThemeKit.headlineSmall(context).copyWith(
              color: AppThemeKit.textPrimary,
            ),
          ),
          backgroundColor: AppThemeKit.surface,
          elevation: 0,
          iconTheme: const IconThemeData(color: AppThemeKit.textPrimary),
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        title: Text(
          'Select Segment',
          style: AppThemeKit.headlineSmall(context).copyWith(
            color: AppThemeKit.textPrimary,
          ),
        ),
        backgroundColor: AppThemeKit.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppThemeKit.textPrimary),
      ),
      body: Column(
              children: [
                // Track info card
                Container(
                  margin: const EdgeInsets.all(AppUI.md),
                  padding: const EdgeInsets.all(AppUI.lg),
                  decoration: BoxDecoration(
                    color: AppThemeKit.surface,
                    borderRadius: BorderRadius.circular(AppUI.r20),
                    border: Border.all(
                      color: AppThemeKit.border,
                      width: 0.5,
                    ),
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
                                  color: AppThemeKit.surfaceVariant,
                                  child: Icon(
                                    Icons.music_note_rounded,
                                    color: AppThemeKit.textSecondary,
                                    size: 40,
                                  ),
                                ),
                              )
                            : Container(
                                width: 80,
                                height: 80,
                                color: AppThemeKit.surfaceVariant,
                                child: Icon(
                                  Icons.music_note_rounded,
                                  color: AppThemeKit.textSecondary,
                                  size: 40,
                                ),
                              ),
                      ),
                      const SizedBox(width: AppUI.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              style: AppThemeKit.headlineSmall(context).copyWith(
                                fontSize: 20,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.artist,
                              style: AppThemeKit.bodySmall(context).copyWith(
                                color: AppThemeKit.textSecondary,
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
                  padding: const EdgeInsets.symmetric(horizontal: AppUI.md),
                  child: Container(
                    padding: const EdgeInsets.all(AppUI.md),
                    decoration: BoxDecoration(
                      color: AppThemeKit.rosePinkLight.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(AppUI.r16),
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

                const SizedBox(height: AppUI.lg),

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
                            color: AppThemeKit.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppUI.md),

                        // Segment Timeline Selector
                        SegmentTimelineSelector(
                          totalDuration: _totalDuration!,
                          segmentDurationMs: _segmentDurationMs,
                          startMs: _startMs,
                          isPlaying: _isPlaying,
                          onChanged: _onStartPositionChanged,
                        ),

                        const SizedBox(height: AppUI.md),

                        // Duration info
                        Text(
                          'Segment: ${_formatDuration(_startMs)} - ${_formatDuration(_startMs + _segmentDurationMs)}',
                          style: AppThemeKit.bodySmall(context).copyWith(
                            color: AppThemeKit.textSecondary,
                          ),
                        ),

                        const SizedBox(height: AppUI.xl),

                        // Preview button
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppThemeKit.rosePink,
                            boxShadow: [
                              BoxShadow(
                                color: AppThemeKit.rosePink.withOpacity(0.3),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: IconButton(
                            icon: Icon(
                              _isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: AppThemeKit.onPrimary,
                              size: 32,
                            ),
                            onPressed: _isPlaying ? _stopPreview : _playPreview,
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
                    color: AppThemeKit.surface,
                    border: Border(
                      top: BorderSide(
                        color: AppThemeKit.border,
                        width: 0.5,
                      ),
                    ),
                  ),
                  child: SafeArea(
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _confirmSelection,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppThemeKit.rosePink,
                          foregroundColor: AppThemeKit.onPrimary,
                          padding: const EdgeInsets.symmetric(vertical: AppUI.md),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppUI.r16),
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
                                  fontWeight: FontWeight.w600,
                                  color: AppThemeKit.onPrimary,
                                ),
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

