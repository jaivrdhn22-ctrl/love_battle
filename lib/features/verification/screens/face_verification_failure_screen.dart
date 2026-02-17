import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../shared/widgets/buttons.dart';

/// Premium face verification failure screen
/// Shows when face match fails with helpful tips and retry options
class FaceVerificationFailureScreen extends StatelessWidget {
  const FaceVerificationFailureScreen({
    super.key,
    required this.onRetakeSelfie,
  });

  final VoidCallback onRetakeSelfie;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        // Navigate to photo upload screen on back press
        Navigator.of(context).pushReplacementNamed(
          AppRoutes.photoUploadPremium,
        );
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF1A0F1A), // Dark romantic base
        body: SafeArea(
        child: Container(
          decoration: BoxDecoration(
            // Romantic gradient overlay - magical, cinematic
            gradient: RadialGradient(
              center: Alignment.topCenter,
              radius: 1.5,
              colors: [
                const Color(0xFF2D1B2D).withValues(alpha: 0.8), // Deep purple
                const Color(0xFF1A0F1A), // Dark base
              ],
              stops: const [0.0, 1.0],
            ),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppUI.lg,
              vertical: AppUI.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppUI.xl * 2),
                
                // Icon - Soft, reassuring (not error-like)
                Center(
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppColors.primary.withValues(alpha: 0.3),
                          AppColors.secondary.withValues(alpha: 0.3),
                        ],
                      ),
                    ),
                    child: Icon(
                      Icons.photo_camera_rounded,
                      size: 40,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ),
                const SizedBox(height: AppUI.xl),
                
                // Title - Premium, reassuring
                Text(
                  "Verification didn't match",
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: -0.5,
                    height: 1.2,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppUI.md),
                
                // Subtitle - Soft, helpful
                Text(
                  "Try using clear photos where your face is visible",
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    color: Colors.white.withValues(alpha: 0.75),
                    letterSpacing: 0.2,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppUI.xl * 2),
                
                // Premium tips card
                Container(
                  padding: const EdgeInsets.all(AppUI.lg),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A1F2A).withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.2),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.photo_camera_rounded,
                            size: 24,
                            color: AppColors.primary.withValues(alpha: 0.9),
                          ),
                          const SizedBox(width: AppUI.sm),
                          Text(
                            "Tips for faster approval",
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppUI.md),
                      _buildTipItem("Face clearly visible"),
                      _buildTipItem("No sunglasses"),
                      _buildTipItem("Front face photo"),
                      _buildTipItem("Good lighting"),
                    ],
                  ),
                ),
                const SizedBox(height: AppUI.xl * 2),
                
                // Primary button: Try again
                PremiumCTAButton(
                  label: "Try again",
                  onPressed: onRetakeSelfie,
                  showGradient: true,
                ),
                const SizedBox(height: AppUI.md),
                
                // Secondary button: Change photos
                SecondaryTextButton(
                  label: "Change photos",
                  onPressed: () {
                    Navigator.of(context).pushReplacementNamed(
                      AppRoutes.photoUploadPremium,
                    );
                  },
                ),
                
                const SizedBox(height: AppUI.xl),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildTipItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: AppUI.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 6, right: AppUI.sm),
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.7),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: Colors.white.withValues(alpha: 0.85),
                height: 1.5,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

