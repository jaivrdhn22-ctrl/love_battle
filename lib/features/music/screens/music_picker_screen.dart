import 'dart:async';
import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/navigation/app_transitions.dart';
import '../../../core/theme/theme.dart';
import '../controllers/global_audio_controller.dart';
import '../data/services/music_api_service.dart';
import '../data/models/profile_music_model.dart' as audio_model;
import '../widgets/music_loading_experience.dart';
import 'music_trim_screen.dart';

/// Premium music picker screen for profile setup.
/// 
/// Features:
/// - Search bar with 400ms debounce
/// - Music track search
/// - Results list with preview playback (10 sec)
/// - Navigate to trim screen on selection
class MusicPickerScreen extends StatefulWidget {
  const MusicPickerScreen({super.key});

  @override
  State<MusicPickerScreen> createState() => _MusicPickerScreenState();
}

class _MusicPickerScreenState extends State<MusicPickerScreen> {
  final TextEditingController _searchController = TextEditingController();
  final GlobalAudioController _audioController = GlobalAudioController();
  
  List<Map<String, String>> _searchResults = [];
  bool _isSearching = false;
  String? _previewingTrackId;
  Timer? _debounceTimer;
  Timer? _previewTimer;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _previewTimer?.cancel();
    _audioController.stop();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      _performSearch();
    });
  }

  Future<void> _performSearch() async {
    final query = _searchController.text.trim();

    if (query.isEmpty) {
      if (!mounted) return;
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }

    if (!mounted) return;
    setState(() {
      _isSearching = true;
    });

    try {
      final results = await MusicApiService.searchSongs(query);

      if (!mounted) return;

      final mapped = results.map<Map<String, String>>((item) {
        return {
          'trackId': item['videoId']?.toString() ?? '',
          'title': item['title']?.toString() ?? 'Unknown',
          'artist': item['artist']?.toString() ?? '',
          'imageUrl': item['thumbnail']?.toString() ?? '',
          'previewUrl': item['videoId']?.toString() ?? '',
          'duration': item['duration']?.toString() ?? '',
        };
      }).where((e) => e['trackId']!.isNotEmpty).toList();

      setState(() {
        _searchResults = mapped;
        _isSearching = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
    }
  }

  Future<void> _previewTrack(Map<String, String> track) async {
    // Stop any existing preview
    if (_previewingTrackId != null) {
      await _audioController.stop();
    }

    final trackId = track['trackId'] ?? '';
    if (trackId.isEmpty) return;

    setState(() {
      _previewingTrackId = trackId;
    });

    // Create temporary ProfileMusic for preview (10 seconds)
    // Use audio_model.ProfileMusic for GlobalAudioController
    final previewMusic = audio_model.ProfileMusic(
      trackId: trackId,
      title: track['title'] ?? '',
      artist: track['artist'] ?? '',
      previewUrl: track['previewUrl'] ?? '',
      imageUrl: track['imageUrl'] ?? '',
      startMs: 0,
      durationMs: 10000, // 10 second preview
      addedAt: DateTime.now().toIso8601String(),
    );

    // Play preview using GlobalAudioController
    await _audioController.playProfileMusic('preview_$trackId', previewMusic);

    // Auto-stop after 10 seconds
    _previewTimer?.cancel();
    _previewTimer = Timer(const Duration(seconds: 10), () {
      _audioController.stop();
      if (mounted) {
        setState(() {
          _previewingTrackId = null;
        });
      }
    });
  }

  Future<void> _stopPreview() async {
    _previewTimer?.cancel();
    await _audioController.stop();
    if (mounted) {
      setState(() {
        _previewingTrackId = null;
      });
    }
  }

  Future<void> _navigateToTrimScreen(Map<String, String> track) async {
    await _stopPreview();
    
    // Convert duration string to milliseconds
    final durationString = track['duration'] ?? '';
    int durationMs = 300000; // default 5 minutes

    if (durationString.isNotEmpty) {
      // Case 1: pure seconds (e.g. "215")
      final asInt = int.tryParse(durationString);
      if (asInt != null) {
        durationMs = asInt * 1000;
      } else {
        // Case 2: formatted time (e.g. "3:45" or "1:02:15")
        final parts = durationString.split(':');
        if (parts.length == 2) {
          // mm:ss
          final minutes = int.tryParse(parts[0]) ?? 0;
          final seconds = int.tryParse(parts[1]) ?? 0;
          durationMs = (minutes * 60 + seconds) * 1000;
        } else if (parts.length == 3) {
          // hh:mm:ss
          final hours = int.tryParse(parts[0]) ?? 0;
          final minutes = int.tryParse(parts[1]) ?? 0;
          final seconds = int.tryParse(parts[2]) ?? 0;
          durationMs = (hours * 3600 + minutes * 60 + seconds) * 1000;
        }
      }
    }
    
    final result = await AppNavigator.pushRoute<Map<String, dynamic>>(
      context,
      AppTransitions.fadeSlide(
        MusicTrimScreen(
          trackId: track['trackId'] ?? '',
          title: track['title'] ?? '',
          artist: track['artist'] ?? '',
          previewUrl: track['previewUrl'] ?? '',
          imageUrl: track['imageUrl'] ?? '',
          totalDurationMs: durationMs,
        ),
      ),
    );

    // If music was saved, return the track data
    if (result != null && mounted) {
      AppNavigator.pop(context, {
        'trackId': track['trackId'] ?? '',
        'title': track['title'] ?? '',
        'artist': track['artist'] ?? '',
        'previewUrl': track['previewUrl'] ?? '',
        'imageUrl': track['imageUrl'] ?? '',
        'startMs': result['startMs'],
        'durationMs': result['durationMs'],
        'addedAt': DateTime.now().toIso8601String(),

      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceLayer = isDark
        ? colorScheme.surface.withOpacity(0.85)
        : colorScheme.surface;

    return Scaffold(
      backgroundColor: colorScheme.background,
      appBar: AppBar(
        title: Text(
          'Choose Your Music',
          style: AppThemeKit.headlineSmall(context).copyWith(
            color: colorScheme.onSurface,
          ),
        ),
        backgroundColor: colorScheme.surface,
        elevation: 0,
        iconTheme: IconThemeData(color: colorScheme.onSurface),
      ),
      body: Column(
        children: [
          // Search bar
          Container(
            padding: const EdgeInsets.all(AppUI.md),
            color: surfaceLayer,
            child: DecoratedBox(
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: colorScheme.shadow.withOpacity(0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
            child: TextField(
              controller: _searchController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Search for a song...',
                hintStyle: AppThemeKit.bodyMedium(context).copyWith(
                  color: colorScheme.onSurface.withOpacity(0.6),
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: colorScheme.onSurface,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.clear_rounded,
                          color: colorScheme.onSurface,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          _stopPreview();
                        },
                      )
                    : null,
                filled: true,
                fillColor: colorScheme.surfaceContainerHighest,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppUI.r16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppUI.md,
                  vertical: AppUI.sm,
                ),
              ),
              style: AppThemeKit.bodyMedium(context),
            ),
            ),
          ),

          // Results list
          Expanded(
            child: _isSearching
                ? const MusicLoadingExperience()
                : _searchResults.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.music_note_rounded,
                              size: 64,
                              color: colorScheme.onBackground.withOpacity(0.35),
                            ),
                            const SizedBox(height: AppUI.md),
                            Text(
                              _searchController.text.isEmpty
                                  ? 'Search for your favorite song'
                                  : 'No results found',
                              style: AppThemeKit.bodyMedium(context).copyWith(
                                color: colorScheme.onBackground.withOpacity(0.72),
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(vertical: AppUI.sm),
                        itemCount: _searchResults.length,
                        itemBuilder: (context, index) {
                          final track = _searchResults[index];
                          final isPreviewing = _previewingTrackId == track['trackId'];
                          
                          return _TrackListItem(
                            track: track,
                            isPreviewing: isPreviewing,
                            onPreview: () => _previewTrack(track),
                            onStopPreview: _stopPreview,
                            onTap: () => _navigateToTrimScreen(track),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

/// Premium track list item widget
class _TrackListItem extends StatelessWidget {
  const _TrackListItem({
    required this.track,
    required this.isPreviewing,
    required this.onPreview,
    required this.onStopPreview,
    required this.onTap,
  });

  final Map<String, String> track;
  final bool isPreviewing;
  final VoidCallback onPreview;
  final VoidCallback onStopPreview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceLayer = isDark
        ? colorScheme.surface.withOpacity(0.85)
        : colorScheme.surface;
    final imageUrl = track['imageUrl'] ?? '';
    final title = track['title'] ?? 'Unknown Title';
    final artist = track['artist'] ?? 'Unknown Artist';

    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(
          horizontal: AppUI.md,
          vertical: AppUI.xs,
        ),
        padding: const EdgeInsets.all(AppUI.md),
        decoration: BoxDecoration(
          color: surfaceLayer,
          borderRadius: BorderRadius.circular(AppUI.r16),
          border: Border.all(
            color: colorScheme.outlineVariant.withOpacity(0.55),
            width: 0.5,
          ),
        ),
        child: Row(
          children: [
            // Album image
            ClipRRect(
              borderRadius: BorderRadius.circular(AppUI.r12),
              child: imageUrl.isNotEmpty
                  ? Image.network(
                      imageUrl,
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 64,
                        height: 64,
                        color: colorScheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.music_note_rounded,
                          color: colorScheme.onSurfaceVariant,
                          size: 32,
                        ),
                      ),
                    )
                  : Container(
                      width: 64,
                      height: 64,
                      color: colorScheme.surfaceContainerHighest,
                      child: Icon(
                        Icons.music_note_rounded,
                        color: colorScheme.onSurfaceVariant,
                        size: 32,
                      ),
                    ),
            ),
            const SizedBox(width: AppUI.md),

            // Track info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppThemeKit.bodyLarge(context).copyWith(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    artist,
                    style: AppThemeKit.bodySmall(context).copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),

            // Preview button
            IconButton(
              icon: Icon(
                isPreviewing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: isPreviewing
                    ? AppThemeKit.rosePink
                    : colorScheme.onSurfaceVariant,
              ),
              onPressed: isPreviewing ? onStopPreview : onPreview,
            ),
          ],
        ),
      ),
    );
  }
}

