import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/theme/theme.dart';
import '../../../core/constants/app_ui.dart';
import '../../premium/services/paywall_service.dart';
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
  late final AnimationController _lockPulseController;
  late final AnimationController _unlockBreathController;
  
  late final Animation<double> _entryFadeAnimation;
  late final Animation<Offset> _entryOffsetAnimation;
  late final Animation<double> _unlockScaleAnimation;
  late final Animation<double> _lockPulseScaleAnimation;

  @override
  void initState() {
    super.initState();
    
    _entryController = AnimationController(
      duration: const Duration(milliseconds: 350),
      vsync: this,
    );

    _lockPulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);

    _unlockBreathController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat();

    _entryFadeAnimation = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOut,
    );
    
    _entryOffsetAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _entryController, curve: Curves.easeOutCubic));

    _lockPulseScaleAnimation = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _lockPulseController, curve: Curves.easeInOut),
    );

    _unlockScaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.04).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.04, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
    ]).animate(_unlockBreathController);

    _entryController.forward();
  }

  @override
  void dispose() {
    _entryController.dispose();
    _lockPulseController.dispose();
    _unlockBreathController.dispose();
    super.dispose();
  }

  void _handleUnlock() {
    PaywallService.instance.showForSoulmate(context);
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _entryFadeAnimation,
      child: SlideTransition(
        position: _entryOffsetAnimation,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppThemeKit.rosePinkLight.withOpacity(0.2),
                Colors.white.withOpacity(0.98),
              ],
            ),
            borderRadius: BorderRadius.circular(AppUI.r28),
            border: Border.all(
              color: Colors.white.withOpacity(0.5),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: AppThemeKit.rosePink.withOpacity(0.08),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 12,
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
                  color: AppThemeKit.textPrimary.withOpacity(0.95),
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Your missed soulmate is right there. Unlock to reveal them.',
                style: AppThemeKit.bodyMedium(context).copyWith(
                  color: AppThemeKit.textSecondary.withOpacity(0.8),
                  fontWeight: FontWeight.w500,
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              
              // Gamified Visual Stack Container
              _buildGameStackSection(),
              
              const SizedBox(height: 20),
              _buildUnlockButton(),
              const SizedBox(height: 12),
              _buildKeepSwipingButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGameStackSection() {
    return SizedBox(
      height: 130,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background Left Card (Static)
          Positioned(
            left: 32,
            child: Transform.scale(
              scale: 0.88,
              child: Opacity(
                opacity: 0.2,
                child: _StaticBlurredCard(borderColor: AppThemeKit.rosePink.withOpacity(0.2)),
              ),
            ),
          ),
          // Background Right Card (Static)
          Positioned(
            right: 32,
            child: Transform.scale(
              scale: 0.88,
              child: Opacity(
                opacity: 0.2,
                child: _StaticBlurredCard(borderColor: AppThemeKit.rosePink.withOpacity(0.2)),
              ),
            ),
          ),
          // Center Primary Card (Static representation passed inside)
          Transform.scale(
            scale: 1.02,
            child: _StaticBlurredCard(
              imageUrl: widget.missedProfile?.primaryPhotoUrl ?? '',
              borderColor: AppThemeKit.rosePink.withOpacity(0.35),
              isCenter: true,
            ),
          ),
          
          // High-Performance Pulsing Lock Icon (Only this animates on ticks!)
          AnimatedBuilder(
            animation: _lockPulseScaleAnimation,
            builder: (context, _) {
              return Transform.scale(
                scale: _lockPulseScaleAnimation.value,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.9),
                    border: Border.all(
                      color: Colors.white,
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppThemeKit.rosePink.withOpacity(0.25),
                        blurRadius: 16,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.lock_rounded,
                    size: 20,
                    color: AppThemeKit.rosePink,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildUnlockButton() {
    return Center(
      child: AnimatedScale(
        duration: const Duration(milliseconds: 100),
        scale: 1.0,
        child: AnimatedBuilder(
          animation: _unlockScaleAnimation,
          builder: (context, child) => Transform.scale(
            scale: _unlockScaleAnimation.value,
            child: child,
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 220),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppThemeKit.rosePink, Color(0xFFE85C8F)],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppThemeKit.rosePink.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _handleUnlock,
                borderRadius: BorderRadius.circular(20),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_open_rounded, color: Colors.white, size: 18),
                      SizedBox(width: 8),
                      Text(
                        'Unlock',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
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
    );
  }

  Widget _buildKeepSwipingButton() {
    return Center(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onKeepSwiping,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppThemeKit.textSecondary.withOpacity(0.2),
                width: 1.2,
              ),
            ),
            child: Text(
              'Keep Swiping',
              style: AppThemeKit.bodyMedium(context).copyWith(
                color: AppThemeKit.textSecondary.withOpacity(0.75),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Extracted Static Blurred Card Widget
/// Keeps heavy filter renders completely separated from running tickers
class _StaticBlurredCard extends StatelessWidget {
  const _StaticBlurredCard({
    this.imageUrl = '',
    required this.borderColor,
    this.isCenter = false,
  });

  final String imageUrl;
  final Color borderColor;
  final bool isCenter;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 105,
      height: 105,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppUI.r24),
        border: Border.all(color: borderColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Base View/Placeholder Setup
          if (imageUrl.isNotEmpty)
            Image.network(
              imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _buildCardFallback(),
            )
          else
            _buildCardFallback(),
          
          // Heavy Blur Processed Safely Once
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                color: Colors.black.withOpacity(0.05),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardFallback() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppThemeKit.rosePink.withOpacity(0.2),
            AppThemeKit.rosePink.withOpacity(0.05)
          ],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.favorite_rounded,
        size: isCenter ? 36 : 28,
        color: AppThemeKit.rosePink.withOpacity(0.4),
      ),
    );
  }
}