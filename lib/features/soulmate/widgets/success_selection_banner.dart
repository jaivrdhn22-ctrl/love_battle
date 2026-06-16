import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import '../../../core/theme/theme.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/navigation/app_transitions.dart';
import '../../../features/profile/models/profile_model.dart';
import '../../../features/profile/screens/profile_preview_screen.dart';

/// Success Selection Banner
/// Shows when user picks the REAL soulmate profile
/// Displays actions: View Profile, Like, Pass
class SuccessSelectionBanner extends StatefulWidget {
  const SuccessSelectionBanner({
    super.key,
    required this.profile,
    required this.onLike,
    required this.onPass,
  });

  final AmityProfile profile;
  final VoidCallback onLike;
  final VoidCallback onPass;

  @override
  State<SuccessSelectionBanner> createState() => _SuccessSelectionBannerState();
}

class _SuccessSelectionBannerState extends State<SuccessSelectionBanner>
    with TickerProviderStateMixin {
  late final AnimationController _glowController;
  late final AnimationController _entryController;
  late final AnimationController _likeBreathController;
  late final AnimationController _sweepController;
  
  late final Animation<Offset> _entryOffsetAnimation;
  late final Animation<double> _entryFadeAnimation;
  late final Animation<double> _likeBreathScaleAnimation;
  late final Animation<double> _sweepPositionAnimation;

  double _viewButtonScale = 1.0;
  double _likeButtonScale = 1.0;
  double _passButtonScale = 1.0;

  @override
  void initState() {
    super.initState();
    
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    
    // FIX 1: Changed Curves.fromLinearToEaseOut to Curves.linearToEaseOut
    _entryOffsetAnimation = Tween<Offset>(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _entryController, curve: Curves.linearToEaseOut));

    _entryFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _entryController, curve: Curves.easeOut),
    );

    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);

    _likeBreathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();

    _likeBreathScaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.04).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.04, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
    ]).animate(_likeBreathController);

    _sweepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat();

    _sweepPositionAnimation = Tween<double>(begin: -1.5, end: 1.5).animate(
      CurvedAnimation(parent: _sweepController, curve: Curves.easeInOut),
    );

    _entryController.forward();
  }

  @override
  void dispose() {
    _entryController.dispose();
    _glowController.dispose();
    _likeBreathController.dispose();
    _sweepController.dispose();
    super.dispose();
  }

  void _handleViewProfile(BuildContext context) {
    AppNavigator.pushRoute(
      context,
      AppTransitions.fadeSlide(ProfilePreviewScreen(profile: widget.profile)),
    );
  }

  void _updateScale(_BannerAction action, bool isPressed) {
    setState(() {
      final target = isPressed ? 0.95 : 1.0;
      switch (action) {
        case _BannerAction.view:
          _viewButtonScale = target;
          break;
        case _BannerAction.like:
          _likeButtonScale = target;
          break;
        case _BannerAction.pass:
          _passButtonScale = target;
          break;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _entryFadeAnimation,
      child: SlideTransition(
        position: _entryOffsetAnimation,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppUI.r28),
          child: Stack(
            children: [
              // Core Card Content Layout
              AnimatedBuilder(
                animation: _glowController,
                builder: (context, child) {
                  final glowRadius = 16.0 + (_glowController.value * 12.0);
                  final glowAlpha = 0.03 + (_glowController.value * 0.05);
                  
                  return Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppThemeKit.rosePinkLight.withOpacity(0.25),
                          Colors.white.withOpacity(0.98),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(AppUI.r28),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.6),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppThemeKit.rosePink.withOpacity(glowAlpha),
                          blurRadius: glowRadius,
                          spreadRadius: 0.5,
                          offset: const Offset(0, 4),
                        ),
                        BoxShadow(
                          color: Colors.black.withOpacity(0.06),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: child,
                  );
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(context),
                    const SizedBox(height: 24),
                    _buildActionRow(context),
                  ],
                ),
              ),
              
              // Animated Shimmer Sweep Effect (Isolated to its own layer for performance)
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _sweepPositionAnimation,
                      builder: (context, _) {
                        return Transform.translate(
                          offset: Offset(_sweepPositionAnimation.value * MediaQuery.sizeOf(context).width, 0),
                          child: FractionallySizedBox(
                            widthFactor: 0.4,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.transparent,
                                    Colors.white.withOpacity(0.12),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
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

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppThemeKit.lavender, AppThemeKit.rosePink],
            ),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppThemeKit.lavender.withOpacity(0.2),
                blurRadius: 16,
              ),
            ],
          ),
          child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '✨ Someone from your universe',
                style: AppThemeKit.headlineSmall(context).copyWith(
                  color: AppThemeKit.textPrimary.withOpacity(0.95),
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'You found someone special',
                style: AppThemeKit.bodyMedium(context).copyWith(
                  color: AppThemeKit.textSecondary.withOpacity(0.8),
                  fontWeight: FontWeight.w500,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionRow(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        // View Action
        Expanded(
          child: AnimatedScale(
            duration: const Duration(milliseconds: 100),
            scale: _viewButtonScale,
            child: _CustomBannerButton(
              onTap: () => _handleViewProfile(context),
              onTapDown: () => _updateScale(_BannerAction.view, true),
              onTapUp: () => _updateScale(_BannerAction.view, false),
              borderColor: AppThemeKit.lavender.withOpacity(0.3),
              backgroundColor: Colors.white.withOpacity(0.6),
              icon: Icons.person_outline_rounded,
              iconColor: AppThemeKit.lavender,
              label: 'View',
              textColor: AppThemeKit.lavender,
            ),
          ),
        ),
        const SizedBox(width: 10),
        
        // Like Action (Breathing Animation isolated cleanly)
        Expanded(
          child: AnimatedScale(
            duration: const Duration(milliseconds: 100),
            scale: _likeButtonScale,
            child: AnimatedBuilder(
              animation: _likeBreathScaleAnimation,
              builder: (context, child) => Transform.scale(
                scale: _likeBreathScaleAnimation.value,
                child: child,
              ),
              child: _CustomBannerButton(
                onTap: widget.onLike,
                onTapDown: () => _updateScale(_BannerAction.like, true),
                onTapUp: () => _updateScale(_BannerAction.like, false),
                gradient: const LinearGradient(
                  colors: [AppThemeKit.rosePink, Color(0xFFE85C8F)],
                ),
                icon: Icons.favorite_rounded,
                iconColor: Colors.white,
                label: 'Like',
                textColor: Colors.white,
                hasShadow: true,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        
        // Pass Action
        Expanded(
          child: AnimatedScale(
            duration: const Duration(milliseconds: 100),
            scale: _passButtonScale,
            child: _CustomBannerButton(
              onTap: widget.onPass,
              onTapDown: () => _updateScale(_BannerAction.pass, true),
              onTapUp: () => _updateScale(_BannerAction.pass, false),
              borderColor: AppThemeKit.textSecondary.withOpacity(0.25),
              backgroundColor: Colors.white.withOpacity(0.6),
              icon: Icons.close_rounded,
              iconColor: AppThemeKit.textSecondary.withOpacity(0.8),
              label: 'Pass',
              textColor: AppThemeKit.textSecondary.withOpacity(0.8),
            ),
          ),
        ),
      ],
    );
  }
}

/// Extracted Modular Action Button for Production Neatness
class _CustomBannerButton extends StatelessWidget {
  const _CustomBannerButton({
    required this.onTap,
    required this.onTapDown,
    required this.onTapUp,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.textColor,
    this.backgroundColor,
    this.borderColor, // FIX 2: Handled cleanly down inside BoxDecoration below
    this.gradient,
    this.hasShadow = false,
  });

  final VoidCallback onTap;
  final VoidCallback onTapDown;
  final VoidCallback onTapUp;
  final IconData icon;
  final Color iconColor;
  final String label;
  final Color textColor;
  final Color? backgroundColor;
  final Color? borderColor; // Changed type from BoxBorder? to Color?
  final Gradient? gradient;
  final bool hasShadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        gradient: gradient,
        border: borderColor != null 
            ? Border.all(color: borderColor!, width: 1.2) 
            : Border.all(color: Colors.transparent, width: 0),
        borderRadius: BorderRadius.circular(16),
        boxShadow: hasShadow
            ? [
                BoxShadow(
                  color: AppThemeKit.rosePink.withOpacity(0.3),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                )
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onTapDown: (_) => onTapDown(),
          onTapUp: (_) => onTapUp(),
          onTapCancel: () => onTapUp(),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: iconColor),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// FIX 3: Removed trailing typo syntax breaking the enum block
enum _BannerAction { view, like, pass }

