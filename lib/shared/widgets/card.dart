import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/theme/theme.dart';
import '../../features/profile/models/profile_model.dart';

/// Romantic Premium Profile Card
/// Full-screen scrollable profile with animated text transitions
/// Swipeable from any scroll position
class PremiumProfileCard extends StatefulWidget {
  const PremiumProfileCard({
    super.key,
    required this.profile,
    this.onTap,
    this.onScrollProgress,
  });

  final AmityProfile profile;
  final VoidCallback? onTap;
  final ValueChanged<double>? onScrollProgress;

  @override
  State<PremiumProfileCard> createState() => _PremiumProfileCardState();
}

class _PremiumProfileCardState extends State<PremiumProfileCard> {
  late ScrollController _scrollController;
  double _scrollOffset = 0.0;
  double _maxScrollExtent = 0.0;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(() {
      setState(() {
        _scrollOffset = _scrollController.offset;
        _maxScrollExtent = _scrollController.position.maxScrollExtent;
        
        // Calculate scroll progress (0.0 to 1.0) and notify parent
        if (widget.onScrollProgress != null && _maxScrollExtent > 0) {
          final progress = (_scrollOffset / _maxScrollExtent).clamp(0.0, 1.0);
          widget.onScrollProgress!(progress);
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
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    final photos = widget.profile.photos.where((url) => url.isNotEmpty).toList();
    final hasPhotos = photos.isNotEmpty;
    final bool isSinglePhoto = photos.length == 1;
    final double heroHeight = screenHeight;
    
    return GestureDetector(
      onDoubleTap: widget.onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Container(
          width: screenWidth,
          height: screenHeight,
          color: AppThemeKit.background,
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: const ClampingScrollPhysics(),
            child: Column(
              children: [
                // Hero Photo (First Photo) - Full screen with animated text overlay
                if (hasPhotos && photos.isNotEmpty)
                  _HeroPhotoSection(
                    photoUrl: photos.first,
                    screenHeight: heroHeight,
                    screenWidth: screenWidth,
                    profile: widget.profile,
                    scrollOffset: _scrollOffset,
                  )
                else
                  _HeroPhotoSection(
                    photoUrl: '',
                    screenHeight: heroHeight,
                    screenWidth: screenWidth,
                    profile: widget.profile,
                    scrollOffset: _scrollOffset,
                  ),
                
                // Info section that appears between photo 1 and photo 2
                if (photos.length > 1)
  _ScrollInfoSection(
    profile: widget.profile,
    scrollOffset: _scrollOffset,
    triggerOffset: heroHeight - 120,
  ),

const SizedBox(height: 16),
                
                // Additional Photos (Photo 2+) - Clean, full-width, no overlay with soft spacing
                if (photos.length > 1)
  ...photos.sublist(1).map((photoUrl) {
    return Padding(
      padding: EdgeInsets.only(top: screenHeight * 0.06),
      child: _CleanPhotoSection(
        photoUrl: photoUrl,
        screenHeight: screenHeight,
        screenWidth: screenWidth,
      ),
    );
  }).toList(),
                
                // Info cards section - appears after all photos
                _InfoCardsSection(
                  profile: widget.profile,
                  screenWidth: screenWidth,
                ),
                
                // Bottom padding for action buttons
                SizedBox(height: screenHeight * 0.15),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Hero Photo (First Photo) with animated frosted glass overlay
class _HeroPhotoSection extends StatelessWidget {
  const _HeroPhotoSection({
    required this.photoUrl,
    required this.screenHeight,
    required this.screenWidth,
    required this.profile,
    required this.scrollOffset,
  });

  final String photoUrl;
  final double screenHeight;
  final double screenWidth;
  final AmityProfile profile;
  final double scrollOffset;

  @override
  Widget build(BuildContext context) {
    final photo1Height = this.screenHeight;
    
    // 0% → 62% scroll: Name moves slightly downward but stays ABOVE photo-1 bottom
    final nameMovementStart = 0.0;
    final nameMovementEnd = photo1Height * 0.62;
    final nameMovementProgress = ((scrollOffset - nameMovementStart) / 
        (nameMovementEnd - nameMovementStart)).clamp(0.0, 1.0);
    
    // KEEP name ALWAYS visible on initial load
    final initialNameBottom = photo1Height * 0.24;
    final finalNameBottom   = photo1Height * 0.12; // was 0.07
    final nameBottom = initialNameBottom + 
        (finalNameBottom - initialNameBottom) * nameMovementProgress.clamp(0.0, 1.0);
    
    // 62% → 78% scroll: Name starts fading out
    final nameFadeStart = photo1Height * 0.62;
    final nameFadeEnd = photo1Height * 0.78;
    final nameFadeProgress = ((scrollOffset - nameFadeStart) / 
        (nameFadeEnd - nameFadeStart)).clamp(0.0, 1.0);
    final nameOpacity = 1.0 - nameFadeProgress.clamp(0.0, 1.0);
    
    final blurOpacity = nameOpacity;
    
    // Info stays attached to name until 62%, then fades out during 62% → 78%
    final infoOverlayFadeStart = photo1Height * 0.62;
    final infoOverlayFadeEnd = photo1Height * 0.78;
    final infoOverlayFadeProgress = ((scrollOffset - infoOverlayFadeStart) / 
        (infoOverlayFadeEnd - infoOverlayFadeStart)).clamp(0.0, 1.0);
    final infoOverlayOpacity = 1.0 - infoOverlayFadeProgress.clamp(0.0, 1.0);
    
    return Container(
      width: screenWidth,
      height: photo1Height,
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Photo - full screen, edge-to-edge, BoxFit.cover
          Image.network(
            photoUrl,
            width: screenWidth,
            height: photo1Height,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              color: Colors.grey.shade200,
              alignment: Alignment.center,
              child: Icon(
                Icons.person_rounded,
                size: 64,
                color: AppThemeKit.textSecondary,
              ),
            ),
          ),
          
          // Frosted glass overlay with name and basic info
          // Only visible when scrollOffset < 78% (detach finish)
          if (scrollOffset < photo1Height * 0.78)
            Positioned(
              left: AppThemeKit.spacingMD,
              right: AppThemeKit.spacingMD,
              bottom: nameBottom,
              child: Opacity(
                opacity: blurOpacity,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(
                      sigmaX: 20 * blurOpacity,
                      sigmaY: 20 * blurOpacity,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppThemeKit.spacingLG,
                        vertical: AppThemeKit.spacingMD,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2 * blurOpacity),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.3 * blurOpacity),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Name - always visible in overlay while overlay exists
                          Opacity(
                            opacity: nameOpacity,
                            child: Text(
                              profile.name,
                              style: AppThemeKit.headlineMedium.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          
                        ],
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

/// Info section that appears between photo 1 and photo 2
class _ScrollInfoSection extends StatelessWidget {
  final AmityProfile profile;
  final double scrollOffset;
  final double triggerOffset;

  const _ScrollInfoSection({
    required this.profile,
    required this.scrollOffset,
    required this.triggerOffset,
  });

  @override
  Widget build(BuildContext context) {
    final progress =
        ((scrollOffset - triggerOffset) / 120).clamp(0.0, 1.0);

    if (progress <= 0) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - progress)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.25),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  [
                    if (profile.year.isNotEmpty) profile.year,
                    if (profile.branch.isNotEmpty) profile.branch,
                  ].join(' • '),
                  style: AppThemeKit.bodyMedium.copyWith(
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Clean Photo Section (Photo 2+) - Full-width, no overlay
class _CleanPhotoSection extends StatelessWidget {
  const _CleanPhotoSection({
    required this.photoUrl,
    required this.screenHeight,
    required this.screenWidth,
  });

  final String photoUrl;
  final double screenHeight;
  final double screenWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: screenWidth,
      height: screenHeight,
      color: Colors.transparent,
      child: Image.network(
        photoUrl,
        width: screenWidth,
        height: screenHeight,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          color: Colors.grey.shade200,
          alignment: Alignment.center,
          child: Icon(
            Icons.person_rounded,
            size: 64,
            color: AppThemeKit.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// Info cards section with About, Interests, and other details
class _InfoCardsSection extends StatelessWidget {
  const _InfoCardsSection({
    required this.profile,
    required this.screenWidth,
  });

  final AmityProfile profile;
  final double screenWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppThemeKit.background,
      padding: const EdgeInsets.only(
        top: AppThemeKit.spacingXL,
        left: AppThemeKit.spacingMD,
        right: AppThemeKit.spacingMD,
        bottom: AppThemeKit.spacingXL,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // About Me card
          if (profile.bio.isNotEmpty) ...[
            _InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'About me',
                    style: AppThemeKit.headlineSmall.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppThemeKit.spacingMD),
                  Text(
                    profile.bio,
                    style: AppThemeKit.bodyMedium.copyWith(
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppThemeKit.spacingMD),
          ],
          
          // Interests card
          if (profile.interests.isNotEmpty) ...[
            _InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Interests',
                    style: AppThemeKit.headlineSmall.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppThemeKit.spacingMD),
                  Wrap(
                    spacing: AppThemeKit.spacingSM,
                    runSpacing: AppThemeKit.spacingSM,
                    children: profile.interests.map((interest) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppThemeKit.spacingMD,
                          vertical: AppThemeKit.spacingXS,
                        ),
                        decoration: BoxDecoration(
                          color: AppThemeKit.surfaceVariant,
                          borderRadius: BorderRadius.circular(AppThemeKit.radiusPill),
                        ),
                        child: Text(
                          interest,
                          style: AppThemeKit.bodySmall.copyWith(
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppThemeKit.spacingMD),
          ],
          
          // Basic Info card
          _InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Basic Info',
                  style: AppThemeKit.headlineSmall.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppThemeKit.spacingMD),
                if (profile.branch.isNotEmpty)
                  _InfoRow(
                    icon: Icons.school_rounded,
                    label: 'Course',
                    value: profile.branch,
                  ),
                if (profile.year.isNotEmpty) ...[
                  const SizedBox(height: AppThemeKit.spacingSM),
                  _InfoRow(
                    icon: Icons.calendar_today_rounded,
                    label: 'Year',
                    value: profile.year,
                  ),
                ],
              ],
            ),
          ),
        ],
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
        horizontal: AppThemeKit.spacingLG,
        vertical: AppThemeKit.spacingLG + 4, // Extra vertical padding for premium feel
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppThemeKit.radius20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 4),
            spreadRadius: 0,
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
            spreadRadius: 0,
          ),
        ],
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
          color: AppThemeKit.textSecondary,
        ),
        const SizedBox(width: AppThemeKit.spacingSM),
        Text(
          '$label: ',
          style: AppThemeKit.bodyMedium.copyWith(
            color: AppThemeKit.textSecondary,
          ),
        ),
        Text(
          value,
          style: AppThemeKit.bodyMedium.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}