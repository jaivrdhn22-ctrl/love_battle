import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_text.dart';
import '../../../core/theme/theme.dart';
import '../../../core/ui/global_background.dart';
import '../../../core/utils/safe_state_reset_mixin.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/app_textfield.dart';

/// Email Verification Screen Polish
/// Enlarge illustration to 28–32% width
/// Tighter text block max 3 lines
/// Input fields radius 16 border 1.2
class EmailVerificationScreen extends StatefulWidget {
  const EmailVerificationScreen({super.key});

  @override
  State<EmailVerificationScreen> createState() => _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> with SafeStateResetMixin {
  final TextEditingController _emailController = TextEditingController();
  final UserService _userService = UserService();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  bool get isLoadingActive => _isLoading;

  @override
  void resetLoadingState() {
    setState(() {
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _verifyEmail() async {
    final email = _emailController.text.trim();
    
    if (email.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter your email address';
      });
      return;
    }

    // Only allow Amity emails
    if (!email.endsWith("@amity.edu") &&
        !email.endsWith("@amityuniversity.edu")) {
      setState(() {
        _errorMessage =
            'Only Amity University email addresses are allowed.\n'
            'Please use an email ending with @amity.edu or @amityuniversity.edu';
      });
      return;
    }

    setState(() {
      _errorMessage = null;
      _isLoading = true;
    });

    try {
      // Check onboarding step - single source of truth for routing
      final userData = await _userService.getCurrentUserData();
      
      if (mounted) {
        if (userData != null) {
          final step = userData['onboardingStep'] ?? 'gender';
          
          // If onboarding is completed, go to home
          if (step != 'gender' && step != 'profile' && step != 'interests' && step != 'questions') {
            final gender = userData['gender']?.toString() ?? 'female';
            AppNavigator.pushReplacementNamed(
              context,
              AppRoutes.home,
              arguments: gender,
            );
          } else {
            // Continue onboarding flow based on step
            if (step == 'gender') {
              AppNavigator.pushReplacementNamed(
                context,
                AppRoutes.genderSelection,
              );
            } else if (step == 'profile') {
              AppNavigator.pushReplacementNamed(
                context,
                AppRoutes.profileSetup,
              );
            } else if (step == 'interests') {
              AppNavigator.pushReplacementNamed(
                context,
                AppRoutes.interests,
              );
            } else if (step == 'questions') {
              AppNavigator.pushReplacementNamed(
                context,
                AppRoutes.soulmateQuestions,
              );
            } else {
              AppNavigator.pushReplacementNamed(
                context,
                AppRoutes.genderSelection,
              );
            }
          }
        } else {
          // No user data - start onboarding
          AppNavigator.pushReplacementNamed(
            context,
            AppRoutes.genderSelection,
          );
        }
      }
    } catch (e) {
      // Fail-safe: if check fails, default to onboarding
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        AppNavigator.pushReplacementNamed(
          context,
          AppRoutes.genderSelection,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        title: const Text('Verify Email'),
        backgroundColor: Colors.transparent,
      ),
      body: GlobalBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppThemeKit.spacingXL),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 24),
                      // Mail icon with subtle radial glow
                      Container(
                        width: screenWidth * 0.28, // Slightly reduced from 30%
                        height: screenWidth * 0.28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppThemeKit.rosePink.withOpacity(0.15),
                              blurRadius: 40,
                              spreadRadius: 10,
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.email_outlined,
                          size: screenWidth * 0.28,
                          color: AppThemeKit.rosePink,
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Tighter text block max 3 lines
                      Text(
                        'Verify Your Amity Email',
                        textAlign: TextAlign.center,
                        style: AppThemeKit.headlineSmall(context).copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                        ),
                        maxLines: 1,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'We need to verify that you\'re an Amity University student.',
                        textAlign: TextAlign.center,
                        style: AppThemeKit.bodyMedium(context).copyWith(
                          color: AppThemeKit.textSecondary,
                        ),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 32),
                      // Input field with radius 16, border 1.2
                      AppTextField(
                        controller: _emailController,
                        labelText: 'Amity Email',
                        hintText: 'student@amity.edu',
                        keyboardType: TextInputType.emailAddress,
                        textCapitalization: TextCapitalization.none,
                        validator: _errorMessage != null
                            ? (_) => _errorMessage
                            : null,
                      ),
                      const SizedBox(height: 16),
                      if (_errorMessage != null)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppThemeKit.error.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(AppThemeKit.radius16),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline,
                                color: AppThemeKit.error,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: AppThemeKit.errorText(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 24),
                      PremiumCTAButton(
                        label: _isLoading ? 'Verifying...' : AppText.continueText,
                        expanded: true,
                        onPressed: _isLoading ? null : _verifyEmail,
                      ),
                      const SizedBox(height: 16),
                      SecondaryTextButton(
                        label: AppText.cancel,
                        onPressed: () {
                          AppNavigator.pop(context);
                        },
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}