import 'package:flutter/material.dart';
import '../../core/constants/app_routes.dart';
import '../../core/theme/theme.dart';
import '../../features/profile/models/profile_model.dart';
import '../../features/profile/screens/photo_viewer_screen.dart';

// AMOR Design System v1 Colors
class _AmorColors {
  static const Color backgroundBase = Color(0xFFFFF9F9); // Luxury White
  static const Color textPrimary = Color(0xFF2F2A2A); // Warm dark
  static const Color textSecondary = Color(0xFF9B8F8F); // Warm gray
}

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

class _PremiumProfileCardState extends State<PremiumProfileCard> {
  late ScrollController _scrollController;
  double _scrollOffset = 0.0;
  double _maxScrollExtent = 0.0;
  double _scrollProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(() {
      setState(() {
        _scrollOffset = _scrollController.offset;
        _maxScrollExtent = _scrollController.position.maxScrollExtent;
        
        // Calculate scroll progress (0.0 to 1.0) and notify parent
        if (_maxScrollExtent > 0) {
          final progress = (_scrollOffset / _maxScrollExtent).clamp(0.0, 1.0);
          _scrollProgress = progress;
          widget.onScrollProgress?.call(progress);
        }
      });
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
      color: _AmorColors.backgroundBase,
      child: Stack(
          children: [
            CustomScrollView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(),
              slivers: [
                _StorytellingFeedSliver(
                  photos: validPhotos,
                  profile: widget.profile,
                  scrollProgress: _scrollProgress,
                ),
              ],
            ),

            /// 🔒 FIXED PREMIUM AMOR (ALWAYS TOP-LEFT)
            Positioned(
              top: MediaQuery.of(context).padding.top + 12,
              left: 16,
              child: _FloatingAmor(scrollProgress: _scrollProgress),
            ),

            /// Premium Profile Icon Button (TOP-RIGHT)
            Positioned(
              top: MediaQuery.of(context).padding.top + 12,
              right: 16,
              child: _PremiumProfileButton(),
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
    final remainingPhotos = photos.skip(1).toList();

    // FIX 1: Hero is 90% of screen, not 100%
    final heroHeight = screenHeight * 0.9;

    // Single source for bio: Firestore 'about' field (mapped to profile.bio via service)
    // Use profile.bio as final source of truth
    final trimmedBio = profile.bio.trim();
    final bioText = trimmedBio.isEmpty 
        ? "This user hasn't added a bio yet." 
        : trimmedBio;

    return SliverList(
      delegate: SliverChildListDelegate([
        // ✅ HERO — 90% OF SCREEN
        SizedBox(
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

        // ✅ GUARANTEED GAP after hero to ensure About Me is visible
        const SizedBox(height: 60),

        // ✅ ABOUT ME — ALWAYS VISIBLE (no conditional rendering)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'A little about me',
                  style: AppThemeKit.headlineSmall.copyWith(
                    fontWeight: FontWeight.w600,
                    color: _AmorColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  bioText,
                  style: AppThemeKit.bodyMedium.copyWith(
                    height: 1.5,
                    color: _AmorColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 32),

        // ✅ REMAINING PHOTOS (after About Me)
        for (int i = 0; i < remainingPhotos.length; i++) ...[
          _PhotoBlock(
            photoUrl: remainingPhotos[i],
            screenWidth: screenWidth,
            height: screenHeight * 0.65, // FIX 4: Taller photos
            allPhotos: photos,
            photoIndex: i + 1, // Index in full photos list (hero is 0, so remaining start at 1)
          ),
          const SizedBox(height: 28),
        ],

        // ✅ INTERESTS CARD
        if (profile.interests.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Interests',
                    style: AppThemeKit.headlineSmall.copyWith(
                      fontWeight: FontWeight.w600,
                      color: _AmorColors.textPrimary,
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
                          color: _AmorColors.backgroundBase,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: _AmorColors.textSecondary.withValues(alpha: 0.2),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          interest,
                          style: AppThemeKit.bodySmall.copyWith(
                            fontWeight: FontWeight.w400,
                            color: _AmorColors.textPrimary,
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
          const SizedBox(height: 28),
        ],

        // ✅ BASIC INFO CARD
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Basic Info',
                  style: AppThemeKit.headlineSmall.copyWith(
                    fontWeight: FontWeight.w600,
                    color: _AmorColors.textPrimary,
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

        const SizedBox(height: 100),
      ]),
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
                  Navigator.pushNamed(
                    context,
                    AppRoutes.photoViewer,
                    arguments: PhotoViewerArgs(
                      photos: allPhotos,
                      initialIndex: photoIndex,
                      profileId: profile.id,
                    ),
                  );
                },
                child: Image.network(
                  photoUrl,
                  width: screenWidth,
                  height: height,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    // Soft neutral placeholder on image load failure (production-safe)
                    return Container(
                      width: screenWidth,
                      height: height,
                      color: _AmorColors.textSecondary.withValues(alpha: 0.1),
                    );
                  },
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    // Subtle loading state
                    return Container(
                      width: screenWidth,
                      height: height,
                      color: _AmorColors.textSecondary.withValues(alpha: 0.05),
                      child: child,
                    );
                  },
                ),
              ),
              // Discover header with scroll-based animations
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: _DiscoverHeader(
                    scrollProgress: scrollProgress,
                  ),
                ),
              ),
              // Bottom gradient overlay (~40% height) for text readability
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: height * 0.4,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.8),
                      ],
                    ),
                  ),
                ),
              ),
              // Name, Year, and Course text overlay - dynamic positioning based on screen height
              Positioned(
                // Move slightly upward: use dynamic positioning (8-10% from bottom)
                // Ensures balanced positioning on all screen sizes
                bottom: height * (screenHeight < 700 ? 0.08 : screenHeight < 900 ? 0.09 : 0.10),
                left: 22,
                right: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Name - visually dominant, elegant, premium (hero focus)
                    Text(
                      profile.name,
                      style: AppThemeKit.headlineLarge.copyWith(
                        color: Colors.white.withValues(alpha: 0.95),
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                        fontSize: AppThemeKit.headlineLarge.fontSize! + 6, // +6px from headlineLarge
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    // Year • Course - secondary, softer contrast, readable
                    if (profile.year.isNotEmpty || profile.branch.isNotEmpty) ...[
                      SizedBox(height: screenHeight * 0.024), // Subtle luxury spacing (2.4% of screen height)
                      Text(
                        [
                          if (profile.year.isNotEmpty) profile.year,
                          if (profile.branch.isNotEmpty) profile.branch,
                        ].join(' • '),
                        style: AppThemeKit.bodyMedium.copyWith(
                          color: Colors.white.withValues(alpha: 0.75), // Softer contrast
                          fontSize: 20,
                          fontWeight: FontWeight.w400,
                          letterSpacing: 0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          width: screenWidth - 32,
          height: height,
          child: GestureDetector(
            onTap: () {
              Navigator.pushNamed(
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
              width: screenWidth - 32,
              height: height,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                // Soft neutral placeholder on image load failure (production-safe)
                return Container(
                  width: screenWidth - 32,
                  height: height,
                  color: _AmorColors.textSecondary.withValues(alpha: 0.1),
                );
              },
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                // Subtle loading state
                return Container(
                  width: screenWidth - 32,
                  height: height,
                  color: _AmorColors.textSecondary.withValues(alpha: 0.05),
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
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 24,
      ),
      decoration: BoxDecoration(
        color: _AmorColors.backgroundBase,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _AmorColors.textSecondary.withValues(alpha: 0.1),
          width: 1,
        ),
      ),
      child: child,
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
          color: _AmorColors.textSecondary,
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            '$label: ',
            style: AppThemeKit.bodyMedium.copyWith(
              color: _AmorColors.textSecondary,
              fontSize: 16,
              fontWeight: FontWeight.w400,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Flexible(
          child: Text(
            value,
            style: AppThemeKit.bodyMedium.copyWith(
              fontWeight: FontWeight.w500,
              color: _AmorColors.textPrimary,
              fontSize: 16,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Discover header with scroll-based animations
class _DiscoverHeader extends StatelessWidget {
  const _DiscoverHeader({
    required this.scrollProgress,
  });

  final double scrollProgress;

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}

class _FloatingAmor extends StatelessWidget {
  const _FloatingAmor({
    required this.scrollProgress,
  });

  final double scrollProgress;

  @override
  Widget build(BuildContext context) {
    final p = scrollProgress.clamp(0.0, 1.0);

    // ✅ Start BIG → shrink to CURRENT size → lock
    final double scale = p < 0.25
        ? 1.28 - (p / 0.25) * 0.28 // 1.28 → 1.0
        : 1.0;                    // 🔒 lock at current size

    return Transform.scale(
      scale: scale,
      alignment: Alignment.centerLeft,
      child: Text(
        'amor',
        style: AppThemeKit.headlineLarge.copyWith(
          color: AppThemeKit.rosePink,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// Premium circular Profile icon button (TOP-RIGHT)
class _PremiumProfileButton extends StatelessWidget {
  const _PremiumProfileButton();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Navigator.pushNamed(context, AppRoutes.myProfile);
        },
        borderRadius: BorderRadius.circular(22),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.95),
            shape: BoxShape.circle,
            border: Border.all(
              color: AppThemeKit.rosePink.withValues(alpha: 0.3),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(
            Icons.person_outline_rounded,
            color: AppThemeKit.rosePink,
            size: 22,
          ),
        ),
      ),
    );
  }
}