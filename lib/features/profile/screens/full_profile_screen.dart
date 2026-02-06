import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // For haptic feedback

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/services/match_service.dart';
import '../../../shared/services/auth_service.dart';
import '../models/profile_model.dart';
import 'photo_viewer_screen.dart';

class FullProfileArgs {
  const FullProfileArgs({
    required this.profile,
    this.readOnly = false,
  });

  final AmityProfile profile;
  final bool readOnly;
}

class FullProfileScreen extends StatefulWidget {
  const FullProfileScreen({super.key, required this.args});

  final FullProfileArgs args;

  @override
  State<FullProfileScreen> createState() => _FullProfileScreenState();
}

class _FullProfileScreenState extends State<FullProfileScreen> {
  int _activePhotoIndex = 0;
  final MatchService _matchService = MatchService();
  final AuthService _authService = AuthService();
  bool _isRemovingMatch = false;

  Future<void> _handleRemoveMatch() async {
    if (_isRemovingMatch) return;

    // Premium haptic feedback
    HapticFeedback.selectionClick();

    final currentUid = _authService.currentUser?.uid ?? '';
    if (currentUid.isEmpty) return;

    setState(() => _isRemovingMatch = true);
    try {
      await _matchService.removeMatch(currentUid, widget.args.profile.id);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error removing match'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRemovingMatch = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.args.profile;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final imageHeight = screenHeight * 0.75;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Image Hero Section (75% height)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: imageHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Image PageView with smooth physics
                PageView.builder(
                  itemCount: profile.photos.length,
                  onPageChanged: (i) =>
                      setState(() => _activePhotoIndex = i),
                  physics: const BouncingScrollPhysics(),
                  itemBuilder: (context, index) {
                    final url = profile.photos[index];
                    // Unique hero tag for each photo to enable smooth animation
                    final heroTag = 'profile-photo-full-${profile.id}-$index';
                    
                    if (url.trim().isEmpty) {
                      final placeholder = Container(
                        color: AppColors.surfaceVariant,
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.person_rounded,
                          size: 64,
                          color: AppColors.textSecondary,
                        ),
                      );
                      return GestureDetector(
                        // ✅ FIXED: Changed from onTap to onDoubleTap
                        onDoubleTap: () {
                          debugPrint('📸 DOUBLE TAP → PHOTO VIEWER (index: $index)');
                          Navigator.pushNamed(
                            context,
                            AppRoutes.photoViewer,
                            arguments: PhotoViewerArgs(
                              photos: profile.photos,
                              initialIndex: index,
                              profileId: profile.id,
                            ),
                          );
                        },
                        child: Hero(tag: heroTag, child: placeholder),
                      );
                    }
                    final image = Image.network(
                      url,
                      fit: BoxFit.cover,
                      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                        if (wasSynchronouslyLoaded) return child;
                        return AnimatedOpacity(
                          opacity: frame == null ? 0 : 1,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                          child: child,
                        );
                      },
                      errorBuilder: (_, __, ___) => Container(
                        color: AppColors.surfaceVariant,
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.broken_image_rounded,
                          size: 56,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    );
                    return GestureDetector(
                      // ✅ FIXED: Changed from onTap to onDoubleTap
                      onDoubleTap: () {
                        debugPrint('📸 DOUBLE TAP → PHOTO VIEWER (index: $index)');
                        Navigator.pushNamed(
                          context,
                          AppRoutes.photoViewer,
                          arguments: PhotoViewerArgs(
                            photos: profile.photos,
                            initialIndex: index,
                            profileId: profile.id,
                          ),
                        );
                      },
                      child: Hero(tag: heroTag, child: image),
                    );
                  },
                ),
                // Ultra-soft cinematic gradient overlay
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  height: imageHeight * 0.45,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.20),
                          Colors.black.withOpacity(0.45),
                          Colors.black.withOpacity(0.65),
                        ],
                        stops: const [0.0, 0.4, 0.7, 1.0],
                      ),
                    ),
                  ),
                ),
                // Top controls - Back button only
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: 8,
                      top: 8,
                    ),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: _PremiumTapButton(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.40),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withOpacity(0.15),
                              width: 0.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.25),
                                blurRadius: 12,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white.withOpacity(0.95),
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // User name and branch/year (bottom-left) with premium backdrop
                Positioned(
                  left: 20,
                  bottom: 28,
                  right: 20,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withOpacity(0.30),
                              Colors.black.withOpacity(0.08),
                            ],
                          ),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.10),
                            width: 0.5,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              profile.name,
                              style: AppThemeKit.headlineMedium.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${profile.branch} • ${profile.year}',
                              style: AppThemeKit.bodyLarge.copyWith(
                                color: Colors.white.withOpacity(0.95),
                                fontWeight: FontWeight.w400,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      if (profile.photos.length > 1) ...[
                        const SizedBox(height: 16),
                        _DotsIndicator(
                          count: profile.photos.length,
                          activeIndex: _activePhotoIndex,
                          activeColor: Colors.white,
                          inactiveColor: Colors.white.withOpacity(0.5),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Bottom Info Section - premium slide-up animation
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) {
                return Transform.translate(
                  offset: Offset(0, 24 * (1 - value)),
                  child: Opacity(
                    opacity: value,
                    child: child,
                  ),
                );
              },
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(30),
                    topRight: Radius.circular(30),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 18,
                      offset: const Offset(0, -6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Ultra-soft premium gradient transition from image to sheet
                    Container(
                      height: 28,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withOpacity(0.06),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                    // Content with LEFT HEAVIER SPINE - INCLUDES HELPER TEXT & BUTTON
                    SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(28, 20, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // About section
                          Text(
                            'About',
                            style: AppThemeKit.headlineSmall.copyWith(
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.35,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            profile.bio,
                            style: AppThemeKit.bodyMedium.copyWith(
                              color: AppColors.textPrimary.withOpacity(0.85),
                              height: 1.65,
                            ),
                          ),
                          if (profile.interests.isNotEmpty) ...[
                            const SizedBox(height: 28),
                            Text(
                              'Interests',
                              style: AppThemeKit.headlineSmall.copyWith(
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.35,
                              ),
                            ),
                            const SizedBox(height: 12),
                            // Chips anchored to left spine
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: profile.interests
                                    .map((interest) => Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.surfaceVariant
                                                .withOpacity(0.75),
                                            borderRadius:
                                                BorderRadius.circular(20),
                                            border: Border.all(
                                              color: Colors.black
                                                  .withOpacity(0.04),
                                            ),
                                          ),
                                          child: Text(
                                            interest,
                                            style: AppThemeKit.bodySmall
                                                .copyWith(
                                              color: AppColors.textPrimary
                                                  .withOpacity(0.85),
                                            ),
                                          ),
                                        ))
                                    .toList(growable: false),
                              ),
                            ),
                          ],

                          // Action section - only show when not in read-only mode
                          if (!widget.args.readOnly) ...[
                            // Vertical spacing before action section
                            const SizedBox(height: 24),

                            // Helper text - part of the content flow
                            Text(
                              'You can remove this match anytime',
                              style: AppThemeKit.bodySmall.copyWith(
                                color: AppColors.textSecondary.withOpacity(0.85),
                                fontSize: 12,
                              ),
                            ),

                            const SizedBox(height: 12),

                            // Remove button - centered but connected to content with premium press animation
                            Center(
                              child: _PremiumTapButton(
                                onTap: _isRemovingMatch ? () {} : _handleRemoveMatch,
                                child: SizedBox(
                                  width: 220,
                                  child: OutlinedButton(
                                    onPressed:
                                        _isRemovingMatch ? null : _handleRemoveMatch,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor:
                                          AppThemeKit.rosePink.withOpacity(0.85),
                                      side: BorderSide(
                                        color: AppThemeKit.rosePink
                                            .withOpacity(0.45),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 13,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(22),
                                      ),
                                    ),
                                  child: _isRemovingMatch
                                      ? SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor: AlwaysStoppedAnimation(
                                              AppThemeKit.rosePink
                                                  .withOpacity(0.7),
                                            ),
                                          ),
                                        )
                                      : Text(
                                          'Remove match',
                                          style: AppThemeKit.bodySmall.copyWith(
                                            color: AppThemeKit.rosePink
                                                .withOpacity(0.85),
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                            letterSpacing: 0.2,
                                          ),
                                        ),
                                  ),
                                ),
                              ),
                            ),
                          ],

                          // Bottom spacing
                          const SizedBox(height: 20),
                        ],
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

/// Premium tap button with soft press animation
class _PremiumTapButton extends StatefulWidget {
  const _PremiumTapButton({
    required this.onTap,
    required this.child,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  State<_PremiumTapButton> createState() => _PremiumTapButtonState();
}

class _PremiumTapButtonState extends State<_PremiumTapButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 120),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    _controller.forward();
  }

  void _handleTapUp(TapUpDetails details) {
    _controller.reverse();
    widget.onTap();
  }

  void _handleTapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: GestureDetector(
        onTapDown: _handleTapDown,
        onTapUp: _handleTapUp,
        onTapCancel: _handleTapCancel,
        child: widget.child,
      ),
    );
  }
}

class _DotsIndicator extends StatelessWidget {
  const _DotsIndicator({
    required this.count,
    required this.activeIndex,
    required this.activeColor,
    required this.inactiveColor,
  });

  final int count;
  final int activeIndex;
  final Color activeColor;
  final Color inactiveColor;

  @override
  Widget build(BuildContext context) {
    if (count <= 1) return const SizedBox.shrink();
    return Row(
      children: List.generate(
        count,
        (i) => AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.only(right: 6),
          width: i == activeIndex ? 20 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: i == activeIndex ? activeColor : inactiveColor,
            borderRadius: BorderRadius.circular(999),
            boxShadow: i == activeIndex
                ? [
                    BoxShadow(
                      color: activeColor.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
        ),
      ),
    );
  }
}