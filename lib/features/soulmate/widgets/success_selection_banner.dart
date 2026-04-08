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
      duration: const Duration(milliseconds: 350),
    );
    _entryOffsetAnimation = Tween<Offset>(
      begin: const Offset(0, 0.15),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: Curves.easeOutCubic,
      ),
    );
    _entryFadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: Curves.easeOutCubic,
      ),
    );

    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
      lowerBound: 0.0,
      upperBound: 1.0,
    )..repeat(reverse: true);

    _likeBreathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();
    _likeBreathScaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.03, end: 1.06)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.06, end: 1.03)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
    ]).animate(_likeBreathController);

    _sweepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4600),
    )..repeat();
    _sweepPositionAnimation = Tween<double>(
      begin: -1.35,
      end: 1.35,
    ).animate(
      CurvedAnimation(
        parent: _sweepController,
        curve: Curves.easeInOut,
      ),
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
    final targetScale = isPressed ? 0.97 : 1.0;
    setState(() {
      if (action == _BannerAction.view) {
        _viewButtonScale = targetScale;
      } else if (action == _BannerAction.like) {
        _likeButtonScale = targetScale;
      } else {
        _passButtonScale = targetScale;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _glowController,
        _likeBreathController,
        _sweepController,
      ]),
      builder: (context, child) {
        final glowOpacity = 0.04 + (_glowController.value * 0.04);
        return FadeTransition(
          opacity: _entryFadeAnimation,
          child: SlideTransition(
            position: _entryOffsetAnimation,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppUI.r28),
              child: Stack(
                children: [
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppThemeKit.rosePinkLight.withOpacity(0.26),
                          Colors.white.withOpacity(0.96),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(AppUI.r28),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.44),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppThemeKit.rosePink.withOpacity(glowOpacity),
                          blurRadius: 24,
                          spreadRadius: 0.8,
                          offset: const Offset(0, 4),
                        ),
                        BoxShadow(
                          color: Colors.black.withOpacity(0.09),
                          blurRadius: 18,
                          spreadRadius: 0,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    AppThemeKit.lavender,
                                    AppThemeKit.rosePink,
                                  ],
                                ),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        AppThemeKit.lavender.withOpacity(0.12),
                                    blurRadius: 28,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.auto_awesome_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '✨ Someone from your universe',
                                    style: AppThemeKit.headlineSmall(context).copyWith(
                                      color: AppThemeKit.textPrimary
                                          .withOpacity(0.98),
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.3,
                                      height: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'You found someone special',
                                    style: AppThemeKit.bodyMedium(context).copyWith(
                                      color: AppThemeKit.textSecondary
                                          .withOpacity(0.74),
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: 0.2,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Expanded(
                              child: AnimatedScale(
                                duration: const Duration(milliseconds: 120),
                                scale: _viewButtonScale,
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color:
                                          AppThemeKit.lavender.withOpacity(0.36),
                                      width: 1.2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color:
                                            AppThemeKit.lavender.withOpacity(
                                          0.05,
                                        ),
                                        blurRadius: 16,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: () => _handleViewProfile(context),
                                      onTapDown: (_) =>
                                          _updateScale(_BannerAction.view, true),
                                      onTapUp: (_) =>
                                          _updateScale(_BannerAction.view, false),
                                      onTapCancel: () =>
                                          _updateScale(_BannerAction.view, false),
                                      borderRadius: BorderRadius.circular(18),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 16,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              Colors.white.withOpacity(0.23),
                                              Colors.white.withOpacity(0.08),
                                            ],
                                          ),
                                        ),
                                        child: Opacity(
                                          opacity: 0.65,
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.person_outline_rounded,
                                                size: 18,
                                                color: AppThemeKit.lavender,
                                              ),
                                              const SizedBox(width: 8),
                                              Flexible(
                                                child: Text(
                                                  'View',
                                                  style: TextStyle(
                                                    color: AppThemeKit.lavender,
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14,
                                                    letterSpacing: 0.2,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Transform.scale(
                                scale: _likeBreathScaleAnimation.value,
                                child: AnimatedScale(
                                  duration: const Duration(milliseconds: 120),
                                  scale: _likeButtonScale,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          AppThemeKit.rosePink,
                                          Color(0xFFE85C8F),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(18),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppThemeKit.rosePink
                                              .withOpacity(0.28),
                                          blurRadius: 24,
                                          spreadRadius: 0.6,
                                          offset: const Offset(0, 7),
                                        ),
                                      ],
                                    ),
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: widget.onLike,
                                        onTapDown: (_) => _updateScale(
                                          _BannerAction.like,
                                          true,
                                        ),
                                        onTapUp: (_) => _updateScale(
                                          _BannerAction.like,
                                          false,
                                        ),
                                        onTapCancel: () => _updateScale(
                                          _BannerAction.like,
                                          false,
                                        ),
                                        borderRadius: BorderRadius.circular(18),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 16,
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.favorite_rounded,
                                                size: 18,
                                                color: Colors.white,
                                              ),
                                              const SizedBox(width: 8),
                                              Flexible(
                                                child: Text(
                                                  'Like',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14,
                                                    letterSpacing: 0.2,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: AnimatedScale(
                                duration: const Duration(milliseconds: 120),
                                scale: _passButtonScale,
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: AppThemeKit.textSecondary
                                          .withOpacity(0.29),
                                      width: 1.2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.05),
                                        blurRadius: 14,
                                        offset: const Offset(0, 3),
                                        spreadRadius: 0,
                                      ),
                                    ],
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: widget.onPass,
                                      onTapDown: (_) =>
                                          _updateScale(_BannerAction.pass, true),
                                      onTapUp: (_) =>
                                          _updateScale(_BannerAction.pass, false),
                                      onTapCancel: () =>
                                          _updateScale(_BannerAction.pass, false),
                                      borderRadius: BorderRadius.circular(18),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 16,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              Colors.white.withOpacity(0.18),
                                              Colors.white.withOpacity(0.05),
                                            ],
                                          ),
                                        ),
                                        child: Opacity(
                                          opacity: 0.65,
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.close_rounded,
                                                size: 18,
                                                color: AppThemeKit.textSecondary,
                                              ),
                                              const SizedBox(width: 8),
                                              Flexible(
                                                child: Text(
                                                  'Pass',
                                                  style: TextStyle(
                                                    color: AppThemeKit
                                                        .textSecondary,
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14,
                                                    letterSpacing: 0.2,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Container(
                        height: 1.2,
                        color: Colors.white.withOpacity(0.25),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Transform.translate(
                        offset: Offset(
                          _sweepPositionAnimation.value *
                              MediaQuery.of(context).size.width,
                          0,
                        ),
                        child: FractionallySizedBox(
                          widthFactor: 0.45,
                          alignment: Alignment.center,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Colors.transparent,
                                  Colors.white.withOpacity(0.06),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

enum _BannerAction { view, like, pass }

