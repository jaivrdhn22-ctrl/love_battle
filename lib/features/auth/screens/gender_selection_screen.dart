import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_text.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/state/user_state.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/app_button.dart';

class GenderSelectionScreen extends StatefulWidget {
  const GenderSelectionScreen({super.key});

  @override
  State<GenderSelectionScreen> createState() => _GenderSelectionScreenState();
}

class _GenderSelectionScreenState extends State<GenderSelectionScreen>
    with TickerProviderStateMixin {
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  String? _selectedGender = selectedGenderNotifier.value;
  bool _isLoading = false;
  late AnimationController _entranceController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late AnimationController _buttonController;
  late Animation<double> _buttonOpacityAnimation;
  late Animation<double> _buttonScaleAnimation;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      duration: AppUI.med,
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _entranceController,
      curve: AppUI.curve,
    ));
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _entranceController,
      curve: AppUI.curve,
    ));
    _buttonController = AnimationController(
      duration: AppUI.med,
      vsync: this,
    );
    _buttonOpacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _buttonController,
      curve: AppUI.curve,
    ));
    _buttonScaleAnimation = Tween<double>(
      begin: 0.95,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _buttonController,
      curve: AppUI.curve,
    ));
    _entranceController.forward();
    if (_selectedGender != null) {
      _buttonController.value = 1.0;
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _buttonController.dispose();
    super.dispose();
  }

  void _onGenderTap(String gender) {
    setState(() {
      _selectedGender = gender;
    });
    setSelectedGender(gender);
    // Trigger button animation
    if (_selectedGender != null) {
      _buttonController.forward();
    }
  }

  Future<void> _handleContinue() async {
    if (_selectedGender == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final user = _authService.currentUser;
      if (user == null) {
        throw Exception('No authenticated user');
      }

      // Create or update user in Firestore
      await _userService.createOrUpdateUser(
        uid: user.uid,
        phoneNumber: user.phoneNumber ?? '',
        email: user.email,
        gender: _selectedGender!,
      );

      if (mounted) {
        setSelectedGender(_selectedGender!);
        Navigator.pushNamed(
          context,
          AppRoutes.profileSetup,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
        setState(() {
          _isLoading = false;
        });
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
        title: const Text(AppText.appName),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 24),
                    FadeTransition(
                      opacity: _fadeAnimation,
                      child: SlideTransition(
                        position: _slideAnimation,
                        child: Column(
                          children: [
                            Text(
                              AppText.continueAs,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Select your gender to continue',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 32),
                            _GenderCard(
                              label: 'Female',
                              icon: Icons.female,
                              isSelected: _selectedGender == 'female',
                              onTap: () => _onGenderTap('female'),
                            ),
                            const SizedBox(height: 20),
                            _GenderCard(
                              label: 'Male',
                              icon: Icons.male,
                              isSelected: _selectedGender == 'male',
                              onTap: () => _onGenderTap('male'),
                            ),
                            const SizedBox(height: 32),
                          ],
                        ),
                      ),
                    ),
                    AnimatedBuilder(
                      animation: _buttonController,
                      builder: (context, child) {
                        final isDisabled = _selectedGender == null || _isLoading;
                        return Opacity(
                          opacity: _buttonOpacityAnimation.value * (isDisabled ? 0.6 : 1.0),
                          child: Transform.scale(
                            scale: _buttonScaleAnimation.value,
                            child: AppButton(
                              label: _isLoading ? 'Loading...' : AppText.continueText,
                              expanded: true,
                              onPressed: isDisabled
                                  ? null
                                  : _handleContinue,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    FadeTransition(
                      opacity: _fadeAnimation,
                      child: Text(
                        'You can always update this later in your profile.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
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

class _GenderCard extends StatefulWidget {
  const _GenderCard({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  State<_GenderCard> createState() => _GenderCardState();
}

class _GenderCardState extends State<_GenderCard>
    with TickerProviderStateMixin {
  late AnimationController _selectionController;
  late Animation<double> _checkIconAnimation;

  @override
  void initState() {
    super.initState();
    _selectionController = AnimationController(
      duration: AppUI.med,
      vsync: this,
    );
    _checkIconAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _selectionController,
      curve: AppUI.curve,
    ));
    if (widget.isSelected) {
      _selectionController.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(_GenderCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected != oldWidget.isSelected) {
      if (widget.isSelected) {
        _selectionController.forward();
      } else {
        _selectionController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _selectionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = AppColors.primary;

    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(AppUI.r20),
      child: AnimatedBuilder(
        animation: _selectionController,
        builder: (context, child) {
          final isSelected = _selectionController.value > 0.5;
          // Scale effect: 0.98 → 1.0 during first 120ms (half of 240ms duration)
          // Only animate scale when selecting (value increasing from 0)
          final scaleProgress = (_selectionController.value * 2).clamp(0.0, 1.0);
          final scale = isSelected
              ? (scaleProgress < 1.0
                  ? 0.98 + (0.02 * Curves.easeOut.transform(scaleProgress))
                  : 1.0)
              : 1.0;
          final backgroundTint = isSelected
              ? primaryColor.withValues(alpha: 0.11)
              : AppColors.surface;
          final borderColor = Color.lerp(
            AppColors.border.withValues(alpha: 0.9),
            primaryColor,
            _selectionController.value,
          )!;
          final borderWidth = 1.0 + (0.5 * _selectionController.value);
          final iconColor = isSelected
              ? primaryColor
              : AppColors.textSecondary;
          final textWeight = isSelected
              ? FontWeight.w600
              : FontWeight.w500;
          final elevation = isSelected ? 0.09 : 0.0;

          return Transform.scale(
            scale: scale,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              decoration: BoxDecoration(
                color: backgroundTint,
                borderRadius: BorderRadius.circular(AppUI.r20),
                border: Border.all(
                  color: borderColor,
                  width: borderWidth,
                ),
                boxShadow: elevation > 0
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: elevation),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  Icon(
                    widget.icon,
                    size: 20,
                    color: iconColor,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      widget.label,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: textWeight,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  FadeTransition(
                    opacity: _checkIconAnimation,
                    child: Icon(
                      Icons.check_circle,
                      size: 20,
                      color: primaryColor,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
