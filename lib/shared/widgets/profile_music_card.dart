import 'package:flutter/material.dart';
import '../../core/constants/app_ui.dart';
import '../../core/theme/theme.dart';
import '../../features/profile/models/profile_model.dart';
import '../../features/music/controllers/global_audio_controller.dart';
import '../../features/music/data/models/profile_music_model.dart' as audio_model;

/// Premium glass music card widget for profile music selection.
/// 
/// Used in:
/// - Onboarding flow
/// - MyProfile edit screen
/// 
/// Design: Soft white glass background, album preview,
/// elegant typography, pink accent actions.
class ProfileMusicCard extends StatefulWidget {
  const ProfileMusicCard({
    super.key,
    this.music,
    this.onChooseSong,
    this.onChangeSong,
    this.onRemoveSong,
    this.onPreview,
    this.showPreviewButton = false,
  });

  final ProfileMusic? music;
  final VoidCallback? onChooseSong;
  final VoidCallback? onChangeSong;
  final VoidCallback? onRemoveSong;
  final VoidCallback? onPreview;
  final bool showPreviewButton;

  @override
  State<ProfileMusicCard> createState() => _ProfileMusicCardState();
}

class _ProfileMusicCardState extends State<ProfileMusicCard>
    with SingleTickerProviderStateMixin {
  final GlobalAudioController _audioController = GlobalAudioController();
  bool _isPreviewing = false;
  late AnimationController _scaleController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(
        parent: _scaleController,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    _scaleController.forward();
  }

  void _handleTapUp(TapUpDetails details) {
    _scaleController.reverse();
  }

  void _handleTapCancel() {
    _scaleController.reverse();
  }

  Future<void> _handlePreview() async {
    if (widget.music == null) return;

    if (_isPreviewing) {
      _audioController.stop();
      setState(() => _isPreviewing = false);
      return;
    }

    // Convert ProfileMusic to audio_model.ProfileMusic
    final audioMusic = audio_model.ProfileMusic(
      trackId: widget.music!.trackId,
      title: widget.music!.title,
      artist: widget.music!.artist,
      previewUrl: widget.music!.previewUrl,
      imageUrl: widget.music!.imageUrl ?? '',
      startMs: widget.music!.startMs ?? 0,
      durationMs: widget.music!.durationMs ?? 15000,
      addedAt: widget.music!.addedAt?.toIso8601String() ?? DateTime.now().toIso8601String(),
    );

    await _audioController.playProfileMusic('preview_${widget.music!.trackId}', audioMusic);
    setState(() => _isPreviewing = true);

    // Auto-stop after duration
    Future.delayed(Duration(milliseconds: widget.music!.durationMs ?? 15000), () {
      if (mounted) {
        _audioController.stop();
        setState(() => _isPreviewing = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasMusic = widget.music != null;

    return ScaleTransition(
      scale: _scaleAnimation,
      child: GestureDetector(
        onTapDown: _handleTapDown,
        onTapUp: _handleTapUp,
        onTapCancel: _handleTapCancel,
        onTap: hasMusic ? null : widget.onChooseSong,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.85),
            borderRadius: BorderRadius.circular(AppUI.r28),
            border: Border.all(
              color: Colors.white.withOpacity(0.3),
              width: 0.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: hasMusic ? _buildMusicSelected() : _buildNoMusic(),
        ),
      ),
    );
  }

  Widget _buildNoMusic() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppThemeKit.rosePinkLight.withOpacity(0.5),
                borderRadius: BorderRadius.circular(AppUI.r16),
              ),
              child: Icon(
                Icons.music_note_rounded,
                color: AppThemeKit.rosePink,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your Profile Song',
                    style: AppThemeKit.headlineSmall(context).copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppThemeKit.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Let your soulmate feel your vibe',
                    style: AppThemeKit.bodyMedium(context).copyWith(
                      color: AppThemeKit.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFF6C1CC), Color(0xFFE88FA3)],
            ),
            borderRadius: BorderRadius.circular(AppUI.r20),
            boxShadow: [
              BoxShadow(
                color: AppThemeKit.rosePink.withOpacity(0.25),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Center(
            child: Text(
              'Choose Song',
              style: AppThemeKit.bodyLarge(context).copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMusicSelected() {
    final music = widget.music!;
    final imageUrl = music.imageUrl ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // Album image
            ClipRRect(
              borderRadius: BorderRadius.circular(AppUI.r16),
              child: imageUrl.isNotEmpty
                  ? Image.network(
                      imageUrl,
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 64,
                        height: 64,
                        color: AppThemeKit.surfaceVariant,
                        child: Icon(
                          Icons.music_note_rounded,
                          color: AppThemeKit.textSecondary,
                          size: 32,
                        ),
                      ),
                    )
                  : Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AppThemeKit.surfaceVariant,
                        borderRadius: BorderRadius.circular(AppUI.r16),
                      ),
                      child: Icon(
                        Icons.music_note_rounded,
                        color: AppThemeKit.textSecondary,
                        size: 32,
                      ),
                    ),
            ),
            const SizedBox(width: 16),
            // Song info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    music.title,
                    style: AppThemeKit.bodyLarge(context).copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppThemeKit.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    music.artist,
                    style: AppThemeKit.bodySmall(context).copyWith(
                      color: AppThemeKit.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            // Preview button (if enabled)
            if (widget.showPreviewButton)
              IconButton(
                icon: Icon(
                  _isPreviewing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: AppThemeKit.rosePink,
                ),
                onPressed: _handlePreview,
              ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildActionButton(
                label: 'Change',
                onTap: widget.onChangeSong ?? widget.onChooseSong,
                isPrimary: true,
              ),
            ),
            const SizedBox(width: 12),
            _buildActionButton(
              label: 'Remove',
              onTap: widget.onRemoveSong,
              isPrimary: false,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required String label,
    required VoidCallback? onTap,
    required bool isPrimary,
  }) {
    if (onTap == null) return const SizedBox.shrink();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isPrimary ? 20 : 16,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          gradient: isPrimary
              ? const LinearGradient(
                  colors: [Color(0xFFF6C1CC), Color(0xFFE88FA3)],
                )
              : null,
          color: isPrimary ? null : Colors.transparent,
          borderRadius: BorderRadius.circular(AppUI.r20),
          border: isPrimary
              ? null
              : Border.all(
                  color: AppThemeKit.border,
                  width: 1,
                ),
          boxShadow: isPrimary
              ? [
                  BoxShadow(
                    color: AppThemeKit.rosePink.withOpacity(0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Text(
            label,
            style: AppThemeKit.bodyMedium(context).copyWith(
              color: isPrimary ? Colors.white : AppThemeKit.textSecondary,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ),
    );
  }
}

