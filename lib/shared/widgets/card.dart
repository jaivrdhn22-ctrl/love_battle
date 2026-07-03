import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import '../../core/constants/app_routes.dart';
import '../../core/constants/app_ui.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/theme_extensions.dart';
import '../../features/profile/models/profile_model.dart';
import '../../features/profile/screens/photo_viewer_screen.dart';
import '../../features/profile/models/profile_prompt_model.dart';
import '../../features/profile/widgets/prompt_card.dart';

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

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    final offset = _scrollController.offset;
    final maxExtent = _scrollController.position.maxScrollExtent;

    if (maxExtent > 0) {
      final progress = (offset / maxExtent).clamp(0.0, 1.0);
      _scrollProgress = progress;
      widget.onScrollProgress?.call(progress);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final validPhotos = widget.profile.validPhotos;
    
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

    final List<Widget> blocks = [];
    final int photoCount = photos.length;

    // ─── 1. HERO PHOTO (Photo 1) ────────────────────────────────────────────
    blocks.add(
      RepaintBoundary(
        child: SizedBox(
          height: screenHeight * 0.92,
          child: _HeroPhotoBlock(
            photoUrl: photos.first,
            screenWidth: screenWidth,
            screenHeight: screenHeight,
            height: screenHeight * 0.92,
            profile: profile,
            scrollProgress: scrollProgress,
            allPhotos: photos,
            photoIndex: 0,
          ),
        ),
      ),
    );
    blocks.add(const SizedBox(height: 32));

    // ─── 2. BIO CARD ─────────────────────────────────────────────────────────
    final bioText = profile.bio.trim().isEmpty 
        ? "This user hasn't added a bio yet." 
        : profile.bio.trim();

    blocks.add(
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
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  bioText, 
                  style: AppThemeKit.bodyMedium(context).copyWith(
                    height: 1.6, 
                    fontSize: 15,
                    letterSpacing: 0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    blocks.add(const SizedBox(height: 32));

    // ─── 3. PROMPT 1 ─────────────────────────────────────────────────────────
    if (profile.prompts.isNotEmpty) {
      _addPrompt(blocks, 0);
    }

    // ─── 4. MATRIX LAYOUT ROUTER ─────────────────────────────────────────────
    switch (photoCount) {
      case 1:
        _buildLayoutFor1Photo(blocks);
        break;
      case 2:
        _buildLayoutFor2Photos(blocks, screenWidth, screenHeight);
        break;
      case 3:
        _buildLayoutFor3Photos(blocks, screenWidth, screenHeight);
        break;
      case 4:
        _buildLayoutFor4Photos(blocks, screenWidth, screenHeight);
        break;
      case 5:
        _buildLayoutFor5Photos(blocks, screenWidth, screenHeight);
        break;
      default:
        _buildLayoutFor6PlusPhotos(blocks, screenWidth, screenHeight);
        break;
    }

    // ─── 5. BASIC INFO CARD (Always Last Footer Element) ─────────────────────
    blocks.add(
      RepaintBoundary(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Basic Info', 
                  style: AppThemeKit.headlineSmall(context).copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 18),
                if (profile.branch.isNotEmpty) 
                  _InfoRow(icon: Icons.school_rounded, label: 'Course', value: profile.branch),
                if (profile.year.isNotEmpty) ...[
                  if (profile.branch.isNotEmpty) const SizedBox(height: 14),
                  _InfoRow(icon: Icons.calendar_today_rounded, label: 'Year', value: profile.year),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    blocks.add(const SizedBox(height: 120));

    return SliverList(delegate: SliverChildListDelegate(blocks));
  }

  // ─── MATRIX ROUTER IMPLEMENTATIONS ────────────────────────────────────────

  void _buildLayoutFor1Photo(List<Widget> blocks) {
    if (profile.personalityTraits.isNotEmpty) _addPersonality(blocks);
    if (profile.prompts.length > 1) _addPrompt(blocks, 1);
    if (profile.interests.isNotEmpty) _addInterests(blocks);
    if (profile.prompts.length > 2) _addPrompt(blocks, 2);
  }

  void _buildLayoutFor2Photos(List<Widget> blocks, double width, double height) {
    if (photos.length > 1) _addPhoto(blocks, 1, width, height);
    if (profile.personalityTraits.isNotEmpty) _addPersonality(blocks);
    if (profile.prompts.length > 1) _addPrompt(blocks, 1);
    if (profile.interests.isNotEmpty) _addInterests(blocks);
    if (profile.prompts.length > 2) _addPrompt(blocks, 2);
  }

  void _buildLayoutFor3Photos(List<Widget> blocks, double width, double height) {
    if (photos.length > 1) _addPhoto(blocks, 1, width, height);
    if (profile.personalityTraits.isNotEmpty) _addPersonality(blocks);
    if (photos.length > 2) _addPhoto(blocks, 2, width, height);
    if (profile.prompts.length > 1) _addPrompt(blocks, 1);
    if (profile.interests.isNotEmpty) _addInterests(blocks);
    if (profile.prompts.length > 2) _addPrompt(blocks, 2);
  }

  void _buildLayoutFor4Photos(List<Widget> blocks, double width, double height) {
    if (photos.length > 1) _addPhoto(blocks, 1, width, height);
    if (profile.personalityTraits.isNotEmpty) _addPersonality(blocks);
    if (photos.length > 2) _addPhoto(blocks, 2, width, height);
    if (profile.prompts.length > 1) _addPrompt(blocks, 1);
    if (photos.length > 3) _addPhoto(blocks, 3, width, height);
    if (profile.interests.isNotEmpty) _addInterests(blocks);
    if (profile.prompts.length > 2) _addPrompt(blocks, 2);
  }

  void _buildLayoutFor5Photos(List<Widget> blocks, double width, double height) {
    if (photos.length > 1) _addPhoto(blocks, 1, width, height);
    if (profile.personalityTraits.isNotEmpty) _addPersonality(blocks);
    if (photos.length > 2) _addPhoto(blocks, 2, width, height);
    if (profile.prompts.length > 1) _addPrompt(blocks, 1);
    if (photos.length > 3) _addPhoto(blocks, 3, width, height);
    if (profile.interests.isNotEmpty) _addInterests(blocks);
    if (photos.length > 4) _addPhoto(blocks, 4, width, height);
    if (profile.prompts.length > 2) _addPrompt(blocks, 2);
  }

  void _buildLayoutFor6PlusPhotos(List<Widget> blocks, double width, double height) {
    if (photos.length > 1) _addPhoto(blocks, 1, width, height);
    if (profile.personalityTraits.isNotEmpty) _addPersonality(blocks);
    if (photos.length > 2) _addPhoto(blocks, 2, width, height);
    if (profile.prompts.length > 1) _addPrompt(blocks, 1);
    if (photos.length > 3) _addPhoto(blocks, 3, width, height);
    if (profile.interests.isNotEmpty) _addInterests(blocks);
    if (photos.length > 4) _addPhoto(blocks, 4, width, height);
    if (profile.prompts.length > 2) _addPrompt(blocks, 2);
    if (photos.length > 5) _addPhoto(blocks, 5, width, height);

    // Dynamic safe-catch loop for edge cases with > 6 photos
    if (photos.length > 6) {
      for (int i = 6; i < photos.length; i++) {
        _addPhoto(blocks, i, width, height);
      }
    }
  }

  // ─── COMPONENT CARD WRAPPERS & LAYOUT BUILDERS ────────────────────────────

  void _addPhoto(List<Widget> blocks, int index, double width, double height) {
    blocks.add(
      RepaintBoundary(
        child: _PhotoBlock(
          photoUrl: photos[index],
          screenWidth: width,
          height: height * 0.68,
          allPhotos: photos,
          photoIndex: index,
        ),
      ),
    );
    blocks.add(const SizedBox(height: 32));
  }

  void _addPrompt(List<Widget> blocks, int index) {
    blocks.add(
      RepaintBoundary(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: PremiumPromptCard(
            question: profile.prompts[index].question,
            answer: profile.prompts[index].answer,
          ),
        ),
      ),
    );
    blocks.add(const SizedBox(height: 32));
  }

  void _addPersonality(List<Widget> blocks) {
    blocks.add(
      RepaintBoundary(
        child: _PersonalityInsightsSection(traits: profile.personalityTraits),
      ),
    );
    blocks.add(const SizedBox(height: 32));
  }

  void _addInterests(List<Widget> blocks) {
    blocks.add(
      Builder(
        builder: (context) => RepaintBoundary(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Interests', 
                    style: AppThemeKit.headlineSmall(context).copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 8, 
                    runSpacing: 10,
                    children: profile.interests.map((i) => _buildInterestChip(context, i)).toList(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    blocks.add(const SizedBox(height: 32));
  }

  Widget _buildInterestChip(BuildContext context, String interest) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: context.colors.textPrimary.withOpacity(0.06)),
      ),
      child: Text(
        interest, 
        style: AppThemeKit.bodySmall(context).copyWith(
          fontSize: 14, 
          fontWeight: FontWeight.w500,
          letterSpacing: 0.1,
        ),
      ),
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
        bottomLeft: Radius.circular(32),
        bottomRight: Radius.circular(32),
      ),
      child: SizedBox(
        width: screenWidth,
        height: height,
        child: SafeArea(
          bottom: false,
          child: Stack(
            fit: StackFit.expand,
            children: [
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
                  opacity: (1.0 - (p * 0.04)).clamp(0.96, 1.0),
                  child: Image.network(
                    photoUrl,
                    width: screenWidth,
                    height: height,
                    fit: BoxFit.cover,
                    cacheWidth: decodeWidth,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: context.colors.textSecondary.withOpacity(0.1),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: FractionallySizedBox(
                    heightFactor: 0.45,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: isDark
                              ? [
                                  Colors.transparent, 
                                  Colors.black.withOpacity(0.25), 
                                  Colors.black.withOpacity(0.55), 
                                  Colors.black.withOpacity(0.75)
                                ]
                              : [
                                  Colors.transparent, 
                                  Colors.black.withOpacity(0.06), 
                                  Colors.black.withOpacity(0.14), 
                                  Colors.black.withOpacity(0.22)
                                ],
                          stops: const [0.0, 0.4, 0.7, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 56 + MediaQuery.of(context).padding.bottom * 0.3,
                left: 24, 
                right: 24,
                child: Transform.translate(
                  offset: Offset(0, -12 * p),
                  child: Opacity(
                    opacity: (1.0 - (p * 0.15)).clamp(0.85, 1.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.name,
                          style: AppThemeKit.headlineLarge(context).copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: AppThemeKit.headlineLarge(context).fontSize! + 4,
                            letterSpacing: -0.5,
                            shadows: [
                              Shadow(
                                color: Colors.black.withOpacity(0.22), 
                                offset: const Offset(0, 2), 
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          maxLines: 1, 
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        if (profile.year.isNotEmpty || profile.branch.isNotEmpty)
                          Text(
                            [if (profile.year.isNotEmpty) profile.year, if (profile.branch.isNotEmpty) profile.branch].join('  •  '),
                            style: AppThemeKit.bodyMedium(context).copyWith(
                              color: Colors.white.withOpacity(0.88),
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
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
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: GestureDetector(
          onTap: () => AppNavigator.pushNamed(
            context, 
            AppRoutes.photoViewer, 
            arguments: PhotoViewerArgs(photos: allPhotos, initialIndex: photoIndex),
          ),
          child: Image.network(
            photoUrl,
            width: displayWidth,
            height: height,
            fit: BoxFit.cover,
            cacheWidth: (displayWidth * dpr).round(),
            errorBuilder: (_, __, ___) => Container(
              height: height, 
              color: context.colors.textSecondary.withOpacity(0.1),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 26),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: context.colors.textPrimary.withOpacity(0.04), 
            blurRadius: 24, 
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: context.colors.textSecondary.withOpacity(0.8)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            '$label: ', 
            style: AppThemeKit.bodyMedium(context).copyWith(
              color: context.colors.textSecondary,
              fontSize: 15,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value, 
            style: AppThemeKit.bodyMedium(context).copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
        ),
      ],
    );
  }
}

class _PersonalityInsightsSection extends StatelessWidget {
  const _PersonalityInsightsSection({required this.traits});
  final List<String> traits;

  @override
  Widget build(BuildContext context) {
    if (traits.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 26),
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(AppUI.r28),
          boxShadow: [
            BoxShadow(
              color: context.colors.textPrimary.withOpacity(0.04), 
              blurRadius: 24, 
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Personality', 
              style: AppThemeKit.headlineSmall(context).copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8, 
              runSpacing: 10,
              children: traits.map((trait) => Container(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                decoration: BoxDecoration(
                  color: AppThemeKit.rosePink.withOpacity(0.09), 
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  trait, 
                  style: AppThemeKit.bodyMedium(context).copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppThemeKit.rosePink,
                    letterSpacing: 0.1,
                  ),
                ),
              )).toList(),
            ),
          ],
        ),
      ),
    );
  }
}