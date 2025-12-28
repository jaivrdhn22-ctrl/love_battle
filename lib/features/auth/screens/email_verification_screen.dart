import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_text.dart';
import '../../../core/constants/app_ui.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/app_button.dart';

class EmailVerificationScreen extends StatefulWidget {
  const EmailVerificationScreen({super.key});

  @override
  State<EmailVerificationScreen> createState() => _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  final TextEditingController _emailController = TextEditingController();
  final UserService _userService = UserService();
  bool _isLoading = false;
  String? _errorMessage;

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

    // SUCCESS 🎉
    setState(() {
      _errorMessage = null;
      _isLoading = true;
    });

    try {
      // Check if user has completed onboarding
      final hasCompleted = await _userService.hasCompletedOnboarding();
      
      if (mounted) {
        if (hasCompleted) {
          // Returning user: skip onboarding and go directly to home
          final userData = await _userService.getCurrentUserData();
          final gender = userData?['gender']?.toString() ?? 'female';
          
          Navigator.pushReplacementNamed(
            context,
            AppRoutes.home,
            arguments: gender,
          );
        } else {
          // New user: go through onboarding flow
          Navigator.pushNamed(context, AppRoutes.genderSelection);
        }
      }
    } catch (e) {
      // Fail-safe: if check fails, default to onboarding
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        Navigator.pushNamed(context, AppRoutes.genderSelection);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        title: const Text('Verify Email'),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppUI.lg),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 24),
                    Icon(
                      Icons.email_outlined,
                      size: 64,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Verify Your Amity Email',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'We need to verify that you\'re an Amity University student.\n'
                      'Please enter your Amity email address.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 32),
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textCapitalization: TextCapitalization.none,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: 'Amity Email',
                        hintText: 'student@amity.edu',
                        prefixIcon: const Icon(Icons.email_rounded),
                        errorText: _errorMessage,
                        errorMaxLines: 3,
                      ),
                      onSubmitted: (_) => _verifyEmail(),
                    ),
                    const SizedBox(height: 16),
                    if (_errorMessage != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: theme.colorScheme.onErrorContainer,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onErrorContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 24),
                    AppButton(
                      label: _isLoading ? 'Verifying...' : AppText.continueText,
                      expanded: true,
                      onPressed: _isLoading ? null : _verifyEmail,
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                      },
                      child: Text(
                        AppText.cancel,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}