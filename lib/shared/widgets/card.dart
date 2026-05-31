import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/app_routes.dart';
import '../../core/constants/app_ui.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/theme_extensions.dart';
import '../../features/profile/models/profile_model.dart';
import '../../features/profile/screens/photo_viewer_screen.dart';
import '../../features/music/controllers/global_audio_controller.dart';
import '../../features/music/data/models/profile_music_model.dart' as audio_model;

/// Bumble-like Discover Profile Card
/// Clean, deterministic layout with content-driven sizing
/// PURE UI COMPONENT - NO GESTURE HANDLING
class PremiumProfileCard extends StatefulWidget {
  const PremiumProfileCard({
    super.key,
    required this.profile,
    this.onScrollProgress,
  });

  final AmityProfile profile;
  final ValueChanged<double>? onScrollProgress;

  @override
  State<PremiumProfileCard> createState() => _PremiumProfileCardState();
}

class _PremiumProfileCardState extends State<PremiumProfileCard>
    with AutomaticKeepAliveClientMixin {
  late ScrollController _scrollController;
  double _scrollProgress = 0.0;

  // 🔴 STEP 1 — ADDED THIS VARIABLE
  final ValueNotifier<double> _scrollNotifier = ValueNotifier(0.0);
  
  // Audio controller instance
  final GlobalAudioController _audio = GlobalAudioController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(_onScroll);
    
    // Start music when card becomes visible (postFrameCallback prevents UI rebuild conflict)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      
      final ProfileMusic? music = widget.profile.music;
      
      if (music != null) {
        // Convert ProfileMusic from profile_model to audio_model.ProfileMusic
        final audioMusic = audio_model.ProfileMusic(
          trackId: music.trackId,
          title: music.title,
          artist: music.artist,
          previewUrl: music.previewUrl,
          imageUrl: music.imageUrl ?? '',
          startMs: music.startMs ?? 0,
          durationMs: music.durationMs,
          addedAt: music.addedAt?.toIso8601String() ?? DateTime.now().toIso8601String(),
        );
        _audio.onProfileVisible(widget.profile.id, audioMusic);
      } else {
        _audio.stop();
      }
    });
  }

  // 🔴 STEP 2 — MODIFIED _onScroll() (MOST IMPORTANT)
  void _onScroll() {
    final offset = _scrollController.offset;
    final maxExtent = _scrollController.position.maxScrollExtent;

    if (maxExtent > 0) {
      final progress = (offset / maxExtent).clamp(0.0, 1.0);

      _scrollProgress = progress;
      _scrollNotifier.value = progress; // 🔥 update only notifier
      widget.onScrollProgress?.call(progress);
    }
  }

  @override
  void dispose() {
    _audio.stopForSwipe();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _scrollNotifier.dispose(); // 🔴 STEP 3 — ADDED THIS
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Required for AutomaticKeepAliveClientMixin
    // UI-level validation: filter out null, empty, or whitespace-only URLs
    final validPhotos = widget.profile.validPhotos
        .where((url) {
          final trimmed = url.trim();
          return trimmed.isNotEmpty && trimmed.toLowerCase() != 'null';
        })
        .toList();
    
    // If no valid photos, skip rendering the card
    if (validPhotos.isEmpty) {
      return const SizedBox.shrink();
    }
    
    return Container(
      color: context.colors.background,
      child: Stack(
          children: [
            CustomScrollView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                _StorytellingFeedSliver(
                  photos: validPhotos,
                  profile: widget.profile,
                  scrollProgress: _scrollProgress,
                ),
              ],
            ),
          ],
        ),
    );
  }
}

/// Single vertical storytelling feed - Bumble-style profile layout
/// Interleaves photos and cards in a single Column
class _StorytellingFeedSliver extends StatelessWidget {
  const _StorytellingFeedSliver({
    required this.photos,
    required this.profile,
    required this.scrollProgress,
  });

  final List<String> photos;
  final AmityProfile profile;
  final double scrollProgress;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final screenHeight = mediaQuery.size.height;

    final heroPhoto = photos.first;

    // Hero occupies most of the screen for stronger immersion.
    final heroHeight = screenHeight * 0.94;

    // Single source for bio: Firestore 'about' field (mapped to profile.bio via service)
    // Use profile.bio as final source of truth
    final trimmedBio = profile.bio.trim();
    final bioText = trimmedBio.isEmpty 
        ? "This user hasn't added a bio yet." 
        : trimmedBio;

    // Build dynamic layout based on photo count
    final List<Widget> contentBlocks = [];

    // 1. HERO PHOTO (Photo 1) - Always first
    contentBlocks.add(
      RepaintBoundary(
        child: SizedBox(
          height: heroHeight,
          child: _HeroPhotoBlock(
            photoUrl: heroPhoto,
            screenWidth: screenWidth,
            screenHeight: screenHeight,
            height: heroHeight,
            profile: profile,
            scrollProgress: scrollProgress,
            allPhotos: photos,
            photoIndex: 0,
          ),
        ),
      ),
    );

    // Tighter transition into profile details.
    contentBlocks.add(const SizedBox(height: 32));

    // 2. ABOUT ME - Always second
    contentBlocks.add(
      RepaintBoundary(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'A little about me',
                  style: AppThemeKit.headlineSmall(context).copyWith(
                    fontWeight: FontWeight.w600,
                    color: context.colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  bioText,
                  style: AppThemeKit.bodyMedium(context).copyWith(
                    height: 1.5,
                    color: context.colors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    contentBlocks.add(const SizedBox(height: 20));

    // Dynamic photo and content ordering based on photo count
    final photoCount = photos.length;

    if (photoCount == 1) {
      // 1 PHOTO: About me → Personality → Interests → Basic info
      contentBlocks.add(const SizedBox(height: 40));
      contentBlocks.add(
        RepaintBoundary(
          child: _PersonalityInsightsSection(profileId: profile.id),
        ),
      );
      contentBlocks.add(const SizedBox(height: 28));
    } else if (photoCount == 2) {
      // 2 PHOTOS: About me → Photo 2 → Personality → Interests → Basic info
      if (photos.length > 1) {
        contentBlocks.add(
          RepaintBoundary(
            child: _PhotoBlock(
              photoUrl: photos[1],
              screenWidth: screenWidth,
              height: screenHeight * 0.65,
              allPhotos: photos,
              photoIndex: 1,
            ),
          ),
        );
        contentBlocks.add(const SizedBox(height: 28));
      }
      contentBlocks.add(const SizedBox(height: 40));
      contentBlocks.add(
        RepaintBoundary(
          child: _PersonalityInsightsSection(profileId: profile.id),
        ),
      );
      contentBlocks.add(const SizedBox(height: 28));
    } else if (photoCount == 3) {
      // 3 PHOTOS: About me → Photo 2 → Photo 3 → Personality → Interests → Basic info
      if (photos.length > 1) {
        contentBlocks.add(
          RepaintBoundary(
            child: _PhotoBlock(
              photoUrl: photos[1],
              screenWidth: screenWidth,
              height: screenHeight * 0.65,
              allPhotos: photos,
              photoIndex: 1,
            ),
          ),
        );
        contentBlocks.add(const SizedBox(height: 28));
      }
      if (photos.length > 2) {
        contentBlocks.add(
          RepaintBoundary(
            child: _PhotoBlock(
              photoUrl: photos[2],
              screenWidth: screenWidth,
              height: screenHeight * 0.65,
              allPhotos: photos,
              photoIndex: 2,
            ),
          ),
        );
        contentBlocks.add(const SizedBox(height: 28));
      }
      contentBlocks.add(const SizedBox(height: 40));
      contentBlocks.add(
        RepaintBoundary(
          child: _PersonalityInsightsSection(profileId: profile.id),
        ),
      );
      contentBlocks.add(const SizedBox(height: 28));
    } else if (photoCount == 4) {
      // 4 PHOTOS: About me → Photo 2 → Photo 3 → Personality → Photo 4 → Interests → Basic info
      if (photos.length > 1) {
        contentBlocks.add(
          RepaintBoundary(
            child: _PhotoBlock(
              photoUrl: photos[1],
              screenWidth: screenWidth,
              height: screenHeight * 0.65,
              allPhotos: photos,
              photoIndex: 1,
            ),
          ),
        );
        contentBlocks.add(const SizedBox(height: 28));
      }
      if (photos.length > 2) {
        contentBlocks.add(
          RepaintBoundary(
            child: _PhotoBlock(
              photoUrl: photos[2],
              screenWidth: screenWidth,
              height: screenHeight * 0.65,
              allPhotos: photos,
              photoIndex: 2,
            ),
          ),
        );
        contentBlocks.add(const SizedBox(height: 28));
      }
      contentBlocks.add(const SizedBox(height: 40));
      contentBlocks.add(
        RepaintBoundary(
          child: _PersonalityInsightsSection(profileId: profile.id),
        ),
      );
      contentBlocks.add(const SizedBox(height: 28));
      if (photos.length > 3) {
        contentBlocks.add(
          RepaintBoundary(
            child: _PhotoBlock(
              photoUrl: photos[3],
              screenWidth: screenWidth,
              height: screenHeight * 0.65,
              allPhotos: photos,
              photoIndex: 3,
            ),
          ),
        );
        contentBlocks.add(const SizedBox(height: 28));
      }
    } else if (photoCount >= 5) {
      // 5+ PHOTOS: About me → Photo 2 → Photo 3 → Personality → Photo 4 → Photo 5 → Interests → Basic info
      if (photos.length > 1) {
        contentBlocks.add(
          RepaintBoundary(
            child: _PhotoBlock(
              photoUrl: photos[1],
              screenWidth: screenWidth,
              height: screenHeight * 0.65,
              allPhotos: photos,
              photoIndex: 1,
            ),
          ),
        );
        contentBlocks.add(const SizedBox(height: 28));
      }
      if (photos.length > 2) {
        contentBlocks.add(
          RepaintBoundary(
            child: _PhotoBlock(
              photoUrl: photos[2],
              screenWidth: screenWidth,
              height: screenHeight * 0.65,
              allPhotos: photos,
              photoIndex: 2,
            ),
          ),
        );
        contentBlocks.add(const SizedBox(height: 28));
      }
      contentBlocks.add(const SizedBox(height: 40));
      contentBlocks.add(
        RepaintBoundary(
          child: _PersonalityInsightsSection(profileId: profile.id),
        ),
      );
      contentBlocks.add(const SizedBox(height: 28));
      if (photos.length > 3) {
        contentBlocks.add(
          RepaintBoundary(
            child: _PhotoBlock(
              photoUrl: photos[3],
              screenWidth: screenWidth,
              height: screenHeight * 0.65,
              allPhotos: photos,
              photoIndex: 3,
            ),
          ),
        );
        contentBlocks.add(const SizedBox(height: 28));
      }
      if (photos.length > 4) {
        contentBlocks.add(
          RepaintBoundary(
            child: _PhotoBlock(
              photoUrl: photos[4],
              screenWidth: screenWidth,
              height: screenHeight * 0.65,
              allPhotos: photos,
              photoIndex: 4,
            ),
          ),
        );
        contentBlocks.add(const SizedBox(height: 28));
      }
      // Handle additional photos beyond 5 (if any)
      for (int i = 5; i < photos.length; i++) {
        contentBlocks.add(
          RepaintBoundary(
            child: _PhotoBlock(
              photoUrl: photos[i],
              screenWidth: screenWidth,
              height: screenHeight * 0.65,
              allPhotos: photos,
              photoIndex: i,
            ),
          ),
        );
        contentBlocks.add(const SizedBox(height: 28));
      }
    }

    // INTERESTS CARD - Always after photos and personality
    if (profile.interests.isNotEmpty) {
      contentBlocks.add(
        RepaintBoundary(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Interests',
                    style: AppThemeKit.headlineSmall(context).copyWith(
                      fontWeight: FontWeight.w600,
                      color: context.colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: profile.interests.map((interest) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          // Premium chip: clean white with soft border (Hinge-like)
                          color: context.colors.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: context.colors.textPrimary
                                .withValues(alpha: 0.08),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          interest,
                          style: AppThemeKit.bodySmall(context).copyWith(
                            fontWeight: FontWeight.w400,
                            color: context.colors.textPrimary,
                            fontSize: 14,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      contentBlocks.add(const SizedBox(height: 20));
    }

    // BASIC INFO CARD - Always last
    contentBlocks.add(
      RepaintBoundary(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Basic Info',
                  style: AppThemeKit.headlineSmall(context).copyWith(
                    fontWeight: FontWeight.w600,
                    color: context.colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                if (profile.branch.isNotEmpty)
                  _InfoRow(
                    icon: Icons.school_rounded,
                    label: 'Course',
                    value: profile.branch,
                  ),
                if (profile.year.isNotEmpty) ...[
                  if (profile.branch.isNotEmpty) const SizedBox(height: 10),
                  _InfoRow(
                    icon: Icons.calendar_today_rounded,
                    label: 'Year',
                    value: profile.year,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    // Bottom gap
    contentBlocks.add(const SizedBox(height: 100));

    return SliverList(
      delegate: SliverChildListDelegate(contentBlocks),
    );
  }
}

/// Hero photo block - first photo with name/year/course overlay
class _HeroPhotoBlock extends StatelessWidget {
  const _HeroPhotoBlock({
    required this.photoUrl,
    required this.screenWidth,
    required this.screenHeight,
    required this.height,
    required this.profile,
    required this.scrollProgress,
    required this.allPhotos,
    required this.photoIndex,
  });

  final String photoUrl;
  final double screenWidth;
  final double screenHeight;
  final double height;
  final AmityProfile profile;
  final double scrollProgress;
  final List<String> allPhotos;
  final int photoIndex;

  @override
  Widget build(BuildContext context) {
    final p = scrollProgress.clamp(0.0, 1.0);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final decodeWidth = (screenWidth * dpr).round();
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(28),
        bottomRight: Radius.circular(28),
      ),
      child: SizedBox(
        width: screenWidth,
        height: height,
        child: SafeArea(
          bottom: false,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Photo - edge-to-edge width with error handling
              // Wrapped in GestureDetector to open fullscreen photo viewer on tap
              GestureDetector(
                onTap: () {
                  AppNavigator.pushNamed(
                    context,
                    AppRoutes.photoViewer,
                    arguments: PhotoViewerArgs(
                      photos: allPhotos,
                      initialIndex: photoIndex,
                      profileId: profile.id,
                    ),
                  );
                },
                child: Opacity(
                  // Ultra-subtle cinematic fade while scrolling (keeps everything feeling "alive")
                  opacity: (1.0 - (p * 0.04)).clamp(0.96, 1.0),
                  child: Image.network(
                    photoUrl,
                    width: screenWidth,
                    height: height,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                    cacheWidth: decodeWidth,
                    frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                      if (wasSynchronouslyLoaded) return child;
                      return AnimatedOpacity(
                        opacity: frame == null ? 0 : 1,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                        child: child,
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      // Soft neutral placeholder on image load failure (production-safe)
                      return Container(
                        width: screenWidth,
                        height: height,
                        color: context.colors.textSecondary.withValues(alpha: 0.1),
                      );
                    },
                  ),
                ),
              ),
              // Discover header with scroll-based animations
              // 🎬 Ultra-soft cinematic overlays (performance-safe: gradients only)
              Positioned.fill(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: FractionallySizedBox(
                    heightFactor: 0.45,
                    widthFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: isDark
                              ? [
                                  Colors.transparent,
                                  Color.fromRGBO(0, 0, 0, 0.25),
                                  Color.fromRGBO(0, 0, 0, 0.50),
                                  Color.fromRGBO(0, 0, 0, 0.70),
                                ]
                              : [
                                  Colors.transparent,
                                  Color.fromRGBO(0, 0, 0, 0.08),
                                  Color.fromRGBO(0, 0, 0, 0.12),
                                  Color.fromRGBO(0, 0, 0, 0.18),
                                ],
                          stops: [0.0, 0.4, 0.7, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: FractionallySizedBox(
                    heightFactor: 0.20,
                    widthFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: isDark
                              ? [
                                  Color.fromRGBO(0, 0, 0, 0.20),
                                  Color.fromRGBO(0, 0, 0, 0.08),
                                  Colors.transparent,
                                ]
                              : [
                                  Color.fromRGBO(0, 0, 0, 0.05),
                                  Color.fromRGBO(0, 0, 0, 0.02),
                                  Colors.transparent,
                                ],
                          stops: [0.0, 0.5, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Name, Year, and Course text overlay - dynamic positioning based on screen height
              Positioned(
                // Fixed premium placement for consistent cross-device alignment.
                bottom: 68 + MediaQuery.of(context).padding.bottom * 0.3,
                left: 22,
                right: 22,
                child: Transform.translate(
                  // Hero text floats up subtly as you scroll (premium cinematic motion)
                  offset: Offset(0, -10 * p),
                  child: Opacity(
                    opacity: (1.0 - (p * 0.15)).clamp(0.85, 1.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Name — premium typography (own line, no overlap)
                        Text(
                          profile.name,
                          style: AppThemeKit.headlineLarge(context).copyWith(
                            color:
                                isDark ? Colors.white : context.colors.surface,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                            fontSize: AppThemeKit.headlineLarge(context).fontSize! + 6,
                            shadows: [
                              Shadow(
                                color: isDark
                                    ? Color.fromRGBO(0, 0, 0, 0.25)
                                    : Color.fromRGBO(0, 0, 0, 0.10),
                                offset: Offset(0, 2),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        // Subtitle (year • branch) — kept independent of music widget
                        if (profile.year.isNotEmpty || profile.branch.isNotEmpty)
                          Text(
                            [
                              if (profile.year.isNotEmpty) profile.year,
                              if (profile.branch.isNotEmpty) profile.branch,
                            ].join(' • '),
                            style: AppThemeKit.bodyMedium(context).copyWith(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.82)
                                  : context.colors.surface.withValues(
                                      alpha: 0.70,
                                    ),
                              fontSize: 16,
                              fontWeight: FontWeight.w400,
                              letterSpacing: 0.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Photo block - individual full-width photo
class _PhotoBlock extends StatelessWidget {
  const _PhotoBlock({
    required this.photoUrl,
    required this.screenWidth,
    required this.height,
    required this.allPhotos,
    required this.photoIndex,
  });

  final String photoUrl;
  final double screenWidth;
  final double height;
  final List<String> allPhotos;
  final int photoIndex;

  @override
  Widget build(BuildContext context) {
    final displayWidth = screenWidth - 32;
    final decodeWidth =
        (displayWidth * MediaQuery.devicePixelRatioOf(context)).round();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: SizedBox(
          width: displayWidth,
          height: height,
          child: GestureDetector(
            onTap: () {
              AppNavigator.pushNamed(
                context,
                AppRoutes.photoViewer,
                arguments: PhotoViewerArgs(
                  photos: allPhotos,
                  initialIndex: photoIndex,
                  profileId: null, // Optional: can be added if needed
                ),
              );
            },
            child: Image.network(
              photoUrl,
              width: displayWidth,
              height: height,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              cacheWidth: decodeWidth,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                if (wasSynchronouslyLoaded) return child;
                return AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  child: child,
                );
              },
              errorBuilder: (context, error, stackTrace) {
                // Soft neutral placeholder on image load failure (production-safe)
                return Container(
                  width: displayWidth,
                  height: height,
                  color: context.colors.textSecondary.withValues(alpha: 0.1),
                );
              },
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                // Subtle loading state
                return Container(
                  width: displayWidth,
                  height: height,
                  color: context.colors.textSecondary.withValues(alpha: 0.05),
                  child: child,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// White rounded info card with shadow
class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: context.colors.textPrimary.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Premium glass card for Personality section
/// Glass background with subtle shadow and rounded 28+ corners
class _PremiumGlassCard extends StatelessWidget {
  const _PremiumGlassCard({
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppUI.r28),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppUI.r28),
          gradient: isDark
              ? context.colors.accentGradient
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    context.colors.surface.withOpacity(0.92),
                    context.colors.surface.withOpacity(0.82),
                  ],
                ),
          border: Border.all(
            color: isDark
                ? context.colors.surface.withOpacity(0.14)
                : context.colors.surface.withOpacity(0.35),
            width: 1,
          ),
          boxShadow: isDark
              ? [
                  BoxShadow(
                    color: context.colors.textPrimary.withOpacity(0.12),
                    blurRadius: 30,
                    offset: const Offset(0, 12),
                  ),
                ]
              : [
                  BoxShadow(
                    color: context.colors.textPrimary.withOpacity(0.07),
                    blurRadius: 30,
                    offset: const Offset(0, 12),
                  ),
                  BoxShadow(
                    color: context.colors.textPrimary.withOpacity(0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: child,
      ),
    );
  }
}

/// Info row with icon, label, and value
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: context.colors.textSecondary,
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            '$label: ',
            style: AppThemeKit.bodyMedium(context).copyWith(
              color: context.colors.textSecondary,
              fontSize: 16,
              fontWeight: FontWeight.w400,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Flexible(
          child: Text(
            value,
            style: AppThemeKit.bodyMedium(context).copyWith(
              fontWeight: FontWeight.w500,
              color: context.colors.textPrimary,
              fontSize: 16,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Helper function to get personality traits from soulmate answers
/// Returns max 5 traits, avoiding duplicates in meaning
List<String> _getPersonalityTraits(Map<String, int> answers) {
  final traits = <String>[];
  
  // Define trait mapping for each question
  final questionOrder = ['q1', 'q2', 'q3', 'q4', 'q5', 'q6', 'q7', 'q8', 'q9', 'q10', 'q11', 'q12'];
  
  // Process questions in order and collect traits
  for (final qId in questionOrder) {
    if (traits.length >= 5) break;
    if (!answers.containsKey(qId)) continue;
    
    final answer = answers[qId]!;
    String trait;
    
    switch (qId) {
      case 'q1':
        trait = answer == 0 ? 'Loves cozy time' : 'Adventure seeker';
        break;
      case 'q2':
        trait = answer == 0 ? 'Coffee date person' : 'Fun activity date';
        break;
      case 'q3':
        trait = answer == 0 ? 'Emotionally deep' : 'Spontaneous energy';
        break;
      case 'q4':
        trait = answer == 0 ? 'Texts all day' : 'Call over text';
        break;
      case 'q5':
        trait = answer == 0 ? 'Talks things out' : 'Needs space first';
        break;
      case 'q6':
        trait = answer == 0 ? 'Morning person' : 'Night owl';
        break;
      case 'q7':
        trait = answer == 0 ? 'Passionate lover' : 'Calm & steady';
        break;
      case 'q8':
        trait = answer == 0 ? 'Team decision maker' : 'Trusts intuition';
        break;
      case 'q9':
        trait = answer == 0 ? 'One-on-one person' : 'Social butterfly';
        break;
      case 'q10':
        trait = answer == 0 ? 'Expresses with words' : 'Shows through actions';
        break;
      case 'q11':
        trait = answer == 0 ? 'Planner' : 'Go with flow';
        break;
      case 'q12':
        trait = answer == 0 ? 'Ambitious & driven' : 'Balance focused';
        break;
      default:
        continue;
    }
    
    traits.add(trait);
  }
  
  // Return max 5 traits
  return traits.take(5).toList();
}

/// Personality Insights Section - Premium UI component
/// Fetches soulmate answers and displays personality traits
class _PersonalityInsightsSection extends StatefulWidget {
  const _PersonalityInsightsSection({
    required this.profileId,
  });

  final String profileId;

  @override
  State<_PersonalityInsightsSection> createState() => _PersonalityInsightsSectionState();
}

class _PersonalityInsightsSectionState extends State<_PersonalityInsightsSection>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  List<String>? _cachedTraits;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    
    // Fetch personality data once in initState
    _loadPersonalityData();
  }

  Future<void> _loadPersonalityData() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.profileId)
          .get();

      List<String>? traits;

      if (snapshot.exists) {
        final userData = snapshot.data();
        final soulmateData = userData?['soulmateData'];

        if (soulmateData is Map) {
          final answers = soulmateData['answers'];

          if (answers is Map) {
            final answersMap = <String, int>{};
            answers.forEach((key, value) {
              if (key is String && value is int) {
                answersMap[key] = value;
              }
            });

            if (answersMap.isNotEmpty) {
              traits = _getPersonalityTraits(answersMap);
            }
          }
        }
      }

      if (!mounted) return;

      // 🔥 SINGLE setState only once (NO multiple rebuilds)
      setState(() {
        _cachedTraits = traits;
        _isLoading = false;
      });

      _fadeController.forward();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cachedTraits = null;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox.shrink();
    }

    if (_cachedTraits == null || _cachedTraits!.isEmpty) {
      return const SizedBox.shrink();
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: _PremiumGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Personality',
                style: AppThemeKit.headlineSmall(context).copyWith(
                  fontWeight: FontWeight.w600,
                  color: context.colors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _cachedTraits!.map((trait) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppThemeKit.rosePink.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Text(
                      trait,
                      style: AppThemeKit.bodyMedium(context).copyWith(
                        fontWeight: FontWeight.w500,
                        color: context.colors.textPrimary,
                        fontSize: 14,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}