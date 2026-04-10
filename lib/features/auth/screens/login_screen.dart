import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_text.dart';
import '../../../core/theme/theme.dart';
import '../../../core/state/user_state.dart';
import '../../../core/utils/safe_state_reset_mixin.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/app_textfield.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.gender});

  final String gender;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SafeStateResetMixin {
  late final TextEditingController _phoneController;
  final UserService _userService = UserService();
  bool _isLoading = false;
  bool _hasScheduledAuthRedirect = false;

  @override
  bool get isLoadingActive => _isLoading;

  @override
  void resetLoadingState() {
    setState(() {
      _isLoading = false;
    });
  }

  bool get _isFemale => widget.gender.toLowerCase() == 'female';

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController();
    setSelectedGender(widget.gender);
    _loadUserData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      await _userService.getCurrentUserData();
      // User data loaded, can be used to populate profile if needed
    } catch (e) {
      // Handle error silently for now
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 🔒 HARD GUARD: Redirect to welcome if not authenticated
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _hasScheduledAuthRedirect) return;
        _hasScheduledAuthRedirect = true;
        AppNavigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.welcome,
          (_) => false,
        );
      });
      return const SizedBox.shrink();
    }

    _hasScheduledAuthRedirect = false;

    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text(AppText.login),
        centerTitle: true,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 32),
                    Text(
                      'Continue with your phone number',
                      style: theme.textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'We will use this to create your basic profile.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _isFemale ? Icons.female : Icons.male,
                            size: 18,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Continuing as ${_isFemale ? 'Female' : 'Male'}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Phone number input with +91 prefix, phone icon, 10 digits max
                    AppTextField(
                      controller: _phoneController,
                      labelText: 'Phone number',
                      hintText: '9876543210',
                      keyboardType: TextInputType.phone,
                      prefixText: '+91 ',
                      prefixIcon: const Icon(Icons.phone_rounded, color: AppThemeKit.textSecondary),
                      maxLength: 10,
                    ),
                    const SizedBox(height: 24),
                    PremiumCTAButton(
                      label: _isLoading ? 'Loading...' : AppText.continueText,
                      onPressed: _isLoading
                          ? null
                          : () {
                              AppNavigator.pushNamed(
                                context,
                                AppRoutes.home,
                                arguments: selectedGenderNotifier.value,
                              );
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
    );
  }
}
