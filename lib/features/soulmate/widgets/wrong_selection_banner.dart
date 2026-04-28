import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/theme/theme.dart';
import '../../../core/constants/app_ui.dart';
import '../../premium/presentation/widgets/premium_popup.dart';
import '../../premium/services/paywall_service.dart';
import '../../premium/services/premium_service.dart';
import '../../../features/profile/models/profile_model.dart';

/// Premium Wrong Banner
/// Premium upsell shown when user guesses incorrectly.
class PremiumWrongBanner extends StatefulWidget {
  const PremiumWrongBanner({
    super.key,
    required this.onKeepSwiping,
    this.missedProfile,
  });

  final VoidCallback onKeepSwiping;
  final AmityProfile? missedProfile;

  @override
  State<PremiumWrongBanner> createState() => _PremiumWrongBannerState();
}

class _PremiumWrongBannerState extends State<PremiumWrongBanner>
    with TickerProviderStateMixin {
  late final AnimationController _entryController;
  late final AnimationController _glowController;
  late final AnimationController _lockPulseController;
  late final AnimationController _unlockBreathController;
  late final Animation<double> _entryFadeAnimation;
  late final Animation<Offset> _entryOffsetAnimation;
  late final Animation<double> _unlockScaleAnimation;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      duration: const Duration(milliseconds: 340),
      vsync: this,
    );

    _glowController = AnimationController(
      duration: const Duration(milliseconds: 2600),
      vsync: this,
    )..repeat(reverse: true);

    _lockPulseController = AnimationController(
      duration: const Duration(milliseconds: 1800),
      vsync: this,
    )..repeat(reverse: true);

    _unlockBreathController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat();

    _entryFadeAnimation = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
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

    _unlockScaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.05)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.05, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
    ]).animate(_unlockBreathController);

    _entryController.forward();
  }

  @override
  void dispose() {
    _entryController.dispose();
    _glowController.dispose();
    _lockPulseController.dispose();
    _unlockBreathController.dispose();
    super.dispose();
  }

  void _handleUnlock() {
    PaywallService.instance.showForSoulmate(context);
  }

  @override
  Widget build(BuildContext context) {
    // ALWAYS show UI — no premium check here

    return AnimatedBuilder(
      animation: Listenable.merge([
        _glowController,
        _lockPulseController,
        _unlockBreathController,
      ]),
      builder: (context, _) {
        final glowStrength = 0.16 + (_glowController.value * 0.10);
        final lockPulseScale = 1.0 + (_lockPulseController.value * 0.08);
        final lockGlowStrength = 0.26 + (_lockPulseController.value * 0.18);

        return FadeTransition(
          opacity: _entryFadeAnimation,
          child: SlideTransition(
            position: _entryOffsetAnimation,
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppThemeKit.rosePinkLight.withOpacity(0.22),
                    Colors.white.withOpacity(0.96),
                  ],
                ),
                borderRadius: BorderRadius.circular(AppUI.r28),
                border: Border.all(
                  color: Colors.white.withOpacity(0.48),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppThemeKit.rosePink.withOpacity(glowStrength),
                    blurRadius: 26,
                    spreadRadius: 0.6,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 14,
                    spreadRadius: 0,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'You were so close ✨',
                    style: AppThemeKit.headlineSmall(context).copyWith(
                      color: AppThemeKit.textPrimary.withOpacity(0.97),
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                      height: 1.2,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your missed soulmate is right there. Unlock to reveal them.',
                    style: AppThemeKit.bodyMedium(context).copyWith(
                      color: AppThemeKit.textSecondary.withOpacity(0.78),
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.2,
                      height: 1.35,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  _buildMissedSoulmateStack(
                    lockPulseScale: lockPulseScale,
                    lockGlowStrength: lockGlowStrength,
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: Transform.scale(
                      scale: _unlockScaleAnimation.value,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 220),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppThemeKit.rosePink,
                              Color(0xFFE85C8F),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: AppThemeKit.rosePink.withOpacity(0.34),
                              blurRadius: 28,
                              spreadRadius: 0.8,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: _handleUnlock,
                            borderRadius: BorderRadius.circular(20),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 16,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: const [
                                  Icon(
                                    Icons.lock_open_rounded,
                                    color: Colors.white,
                                    size: 19,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Unlock',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                      letterSpacing: 0.2,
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
                  const SizedBox(height: 14),
                  Center(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: widget.onKeepSwiping,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppThemeKit.textSecondary.withOpacity(0.24),
                              width: 1.2,
                            ),
                            color: Colors.white.withOpacity(0.12),
                          ),
                          child: Text(
                            'Keep Swiping',
                            style: AppThemeKit.bodyMedium(context).copyWith(
                              color: AppThemeKit.textSecondary.withOpacity(0.72),
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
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

  Widget _buildMissedSoulmateStack({
    required double lockPulseScale,
    required double lockGlowStrength,
  }) {
    return SizedBox(
      height: 140,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 18,
            child: Transform.scale(
              scale: 0.92,
              child: Opacity(
                opacity: 0.15,
                child: _buildProfileCard(
                  imageUrl: '',
                  blurSigma: 22,
                  borderColor: AppThemeKit.rosePink.withOpacity(0.28),
                ),
              ),
            ),
          ),
          Positioned(
            right: 18,
            child: Transform.scale(
              scale: 0.92,
              child: Opacity(
                opacity: 0.15,
                child: _buildProfileCard(
                  imageUrl: '',
                  blurSigma: 22,
                  borderColor: AppThemeKit.rosePink.withOpacity(0.28),
                ),
              ),
            ),
          ),
          Transform.scale(
            scale: 1.05,
            child: Opacity(
              opacity: 0.6,
              child: _buildProfileCard(
                imageUrl: widget.missedProfile?.primaryPhotoUrl ?? '',
                blurSigma: 28,
                borderColor: AppThemeKit.rosePink.withOpacity(0.40),
              ),
            ),
          ),
          Transform.scale(
            scale: lockPulseScale,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.78),
                border: Border.all(
                  color: Colors.white.withOpacity(0.62),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppThemeKit.rosePink.withOpacity(lockGlowStrength),
                    blurRadius: 24,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Icon(
                Icons.lock_rounded,
                size: 22,
                color: AppThemeKit.rosePink.withOpacity(0.96),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileCard({
    required String imageUrl,
    required double blurSigma,
    required Color borderColor,
  }) {
    return Container(
      width: 112,
      height: 112,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppUI.r28),
        border: Border.all(
          color: borderColor,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.10),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (imageUrl.isNotEmpty)
            Image.network(
              imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _buildPlaceholder(),
            )
          else
            _buildPlaceholder(),
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
              child: const SizedBox.expand(),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withOpacity(0.24),
                  Colors.black.withOpacity(0.22),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppThemeKit.rosePink.withOpacity(0.26),
            AppThemeKit.rosePink.withOpacity(0.10),
          ],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.favorite_rounded,
        size: 42,
        color: AppThemeKit.rosePink.withOpacity(0.58),
      ),
    );
  }
}