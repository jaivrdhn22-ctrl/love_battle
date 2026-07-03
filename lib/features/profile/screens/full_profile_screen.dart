import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:flutter/services.dart'; // For haptic feedback

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../shared/services/match_service.dart';
import '../../../shared/services/auth_service.dart';
import '../models/profile_model.dart';
import '../widgets/prompt_card.dart';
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

  void _showMenuBottomSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        margin: const EdgeInsets.only(left: 16, right: 16, bottom: 20),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: context.colors.textPrimary.withOpacity(.08),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Remove Match option row
            GestureDetector(
              onTap: () {
                AppNavigator.pop(context); // Close bottom sheet
                _showRemoveMatchConfirmation(context);
              },
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.person_remove, color: Colors.red),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Remove Match 🔥",
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            color: Colors.red,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "You won't see each other again",
                          style: TextStyle(
                            fontSize: 13,
                            color: context.colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const Divider(),
            const SizedBox(height: 12),
            // Cancel button
            Center(
              child: TextButton(
                onPressed: () => AppNavigator.pop(context),
                child: Text(
                  "Cancel",
                  style: TextStyle(
                    fontSize: 15,
                    color: context.colors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showRemoveMatchConfirmation(BuildContext context) {
    HapticFeedback.selectionClick();
    
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          margin: EdgeInsets.only(left: 16, right: 16, bottom: 20),
          padding: EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: context.colors.surface,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: context.colors.textPrimary.withOpacity(.08),
                blurRadius: 30,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // drag handle
              Container(
                width: 40,
                height: 4,
                margin: EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: context.colors.border,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.person_remove, color: Colors.red),
                  ),
                  SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Remove Match",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        "You won't see each other again",
                        style: TextStyle(
                          fontSize: 14,
                          color: context.colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              SizedBox(height: 18),
              Divider(),
              SizedBox(height: 18),
              // REMOVE BUTTON
              GestureDetector(
                onTap: () {
                  AppNavigator.pop(context);
                  _handleRemoveMatch();
                },
                child: Container(
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      colors: [Color(0xFFFF6B6B), Color(0xFFFF8E8E)],
                    ),
                  ),
                  child: Text(
                    "Remove match",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              SizedBox(height: 10),
              TextButton(
                onPressed: () => AppNavigator.pop(context),
                child: Text(
                  "Cancel",
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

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
        AppNavigator.pop(context);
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
      backgroundColor: Colors.transparent,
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
                          AppNavigator.pushNamed(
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
                        AppNavigator.pushNamed(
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
                // Top controls - Back button and 3-dot menu
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16, right: 16, top: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // BACK BUTTON LEFT
                          _PremiumCircleButton(
                            icon: Icons.arrow_back_ios_new,
                            onTap: () => AppNavigator.pop(context),
                          ),
                          // 3 DOT RIGHT (FINAL POSITION)
                          if (!widget.args.readOnly)
                            _PremiumCircleButton(
                              icon: Icons.more_vert,
                              onTap: () => _showMenuBottomSheet(context),
                            ),
                        ],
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
                              style: AppThemeKit.headlineMedium(context).copyWith(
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
                              style: AppThemeKit.bodyLarge(context).copyWith(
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
                  color: context.colors.surface,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(30),
                    topRight: Radius.circular(30),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: context.colors.textPrimary.withOpacity(0.08),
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
                            style: AppThemeKit.headlineSmall(context).copyWith(
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.35,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            profile.bio,
                            style: AppThemeKit.bodyMedium(context).copyWith(
                              color: context.colors.textPrimary.withOpacity(0.85),
                              height: 1.65,
                            ),
                          ),
                          
                          // PROMPTS SECTION
                          if (profile.prompts.isNotEmpty) ...[
                            const SizedBox(height: 28),
                            ...profile.prompts.map((prompt) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: PromptCard(
                                question: prompt.question,
                                answer: prompt.answer,
                              ),
                            )),
                          ],

                          if (profile.interests.isNotEmpty) ...[
                            const SizedBox(height: 28),
                            Text(
                              'Interests',
                              style: AppThemeKit.headlineSmall(context).copyWith(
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
                                            color: context.colors.surface
                                                .withOpacity(0.78),
                                            borderRadius:
                                                BorderRadius.circular(20),
                                            border: Border.all(
                                              color: context.colors.border,
                                            ),
                                          ),
                                          child: Text(
                                            interest,
                                            style: AppThemeKit.bodySmall(context)
                                                .copyWith(
                                              color: context.colors.textPrimary
                                                  .withOpacity(0.85),
                                            ),
                                          ),
                                        ))
                                    .toList(growable: false),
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

/// Premium circle button for top controls
class _PremiumCircleButton extends StatelessWidget {
  const _PremiumCircleButton({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(.35),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(.25),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          icon,
          color: Colors.white,
          size: 22,
        ),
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
