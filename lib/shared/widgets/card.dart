import 'package:flutter/material.dart';
import '../../core/theme/theme.dart';
import '../../features/profile/models/profile_model.dart';

/// Bumble-like Discover Profile Card
/// Clean, deterministic layout with content-driven sizing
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
    // Use model's single source of truth for valid photos
    final validPhotos = widget.profile.validPhotos;
    final photoCount = widget.profile.validPhotoCount;
    
    // Debug logging (temporary for verification)
    assert(photoCount == validPhotos.length, 
        'Photo count mismatch: photoCount=$photoCount, validPhotos.length=${validPhotos.length}');
    debugPrint('[PremiumProfileCard] Profile ${widget.profile.id} (${widget.profile.name}): '
        'photoCount=$photoCount, validPhotos=${validPhotos.length}');
    if (photoCount == 0) {
      debugPrint('[PremiumProfileCard] WARNING: Profile ${widget.profile.id} has ZERO valid photos');
    }
    
    return GestureDetector(
      onDoubleTap: widget.onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Container(
          color: AppThemeKit.background,
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: const ClampingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Photo section - behavior based on photo count
                _PhotoSection(
                  photoCount: photoCount,
                  photos: validPhotos,
                ),
                
                // Info section - renders immediately after photos
                _InfoSection(
                  profile: widget.profile,
                ),
                
                // Bottom padding for action buttons
                const SizedBox(height: 100),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Photo section with deterministic behavior based on photo count
class _PhotoSection extends StatelessWidget {
  const _PhotoSection({
    required this.photoCount,
    required this.photos,
  });

  final int photoCount;
  final List<String> photos;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    
    // Hero section height: 60% of viewport (Bumble-like)
    final heroHeight = screenHeight * 0.6;
    
    // photoCount == 0: ONE placeholder, 60% viewport height, NO images
    if (photoCount == 0) {
      return Container(
        width: screenWidth,
        height: heroHeight,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppThemeKit.surfaceVariant,
              AppThemeKit.background,
            ],
          ),
        ),
        child: Center(
          child: Icon(
            Icons.person_rounded,
            size: 64,
            color: AppThemeKit.textSecondary,
          ),
        ),
      );
    }
    
    // photoCount == 1: ONE Image, 60% viewport height, NO PageView, NO horizontal scroll
    if (photoCount == 1) {
      return Container(
        width: screenWidth,
        height: heroHeight,
        color: Colors.transparent,
        child: Image.network(
          photos.first,
          width: screenWidth,
          height: heroHeight,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            width: screenWidth,
            height: heroHeight,
            color: AppThemeKit.surfaceVariant,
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
    
    // photoCount >= 2: PageView (horizontal swipe), each photo 60% viewport height
    return SizedBox(
      width: screenWidth,
      height: heroHeight,
      child: PageView.builder(
        itemCount: photoCount,
        itemBuilder: (context, index) {
          return Image.network(
            photos[index],
            width: screenWidth,
            height: heroHeight,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              width: screenWidth,
              height: heroHeight,
              color: AppThemeKit.surfaceVariant,
              alignment: Alignment.center,
              child: Icon(
                Icons.person_rounded,
                size: 64,
                color: AppThemeKit.textSecondary,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Info section with name, interests, basic info
/// Renders immediately after last photo
class _InfoSection extends StatelessWidget {
  const _InfoSection({
    required this.profile,
  });

  final AmityProfile profile;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppThemeKit.background,
      padding: const EdgeInsets.symmetric(
        horizontal: AppThemeKit.spacingMD,
        vertical: AppThemeKit.spacingXL,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Name and basic info at top
          Padding(
            padding: const EdgeInsets.only(bottom: AppThemeKit.spacingLG),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  profile.name,
                  style: AppThemeKit.headlineMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                if (profile.year.isNotEmpty || profile.branch.isNotEmpty) ...[
                  const SizedBox(height: AppThemeKit.spacingXS),
                  Text(
                    [
                      if (profile.year.isNotEmpty) profile.year,
                      if (profile.branch.isNotEmpty) profile.branch,
                    ].join(' • '),
                    style: AppThemeKit.bodyMedium.copyWith(
                      color: AppThemeKit.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ],
              ],
            ),
          ),
          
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
            const SizedBox(height: AppThemeKit.spacingLG),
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
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppThemeKit.spacingLG),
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
        vertical: AppThemeKit.spacingLG,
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
        Flexible(
          child: Text(
            '$label: ',
            style: AppThemeKit.bodyMedium.copyWith(
              color: AppThemeKit.textSecondary,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Flexible(
          child: Text(
            value,
            style: AppThemeKit.bodyMedium.copyWith(
              fontWeight: FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
