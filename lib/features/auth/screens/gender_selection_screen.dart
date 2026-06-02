import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_text.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/state/user_state.dart';
import '../../../core/ui/global_background.dart';
import '../../../core/utils/safe_state_reset_mixin.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/buttons.dart';

class GenderSelectionScreen extends StatefulWidget {
  const GenderSelectionScreen({super.key});

  @override
  State<GenderSelectionScreen> createState() => _GenderSelectionScreenState();
}

class _GenderSelectionScreenState extends State<GenderSelectionScreen>
    with TickerProviderStateMixin, SafeStateResetMixin {
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  String? _selectedGender = selectedGenderNotifier.value;
  bool _isLoading = false;
  bool _genderLocked = false;

  @override
  bool get isLoadingActive => _isLoading;

  @override
  void resetLoadingState() {
    setState(() {
      _isLoading = false;
    });
  }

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
    unawaited(_userService.persistOnboardingStep(OnboardingSteps.gender));
    unawaited(_loadLockedGender());
  }

  Future<void> _loadLockedGender() async {
    try {
      final userData = await _userService.getCurrentUserData();
      if (!mounted || userData == null) return;
      if (!UserService.isGenderLocked(userData)) return;

      final locked = userData['gender']!.toString().toLowerCase().trim();
      setState(() {
        _genderLocked = true;
        _selectedGender = locked;
      });
      setSelectedGender(locked);
      _buttonController.forward();
    } catch (_) {}
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _buttonController.dispose();
    super.dispose();
  }

  void _onGenderTap(String gender) {
    if (_genderLocked) return;
    setState(() {
      _selectedGender = gender;
    });
    setSelectedGender(gender);
    if (_selectedGender != null) {
      _buttonController.forward();
    }
  }

  Future<void> _handleContinue() async {
    if (_selectedGender == null) return;

    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final user = _authService.currentUser;

      if (user == null) {
        if (mounted) {
          setState(() => _isLoading = false);
        }
        return;
      }

      try {
        if (!_genderLocked) {
          await _userService.createOrUpdateUser(
            uid: user.uid,
            phoneNumber: user.phoneNumber ?? '',
            email: user.email,
            gender: _selectedGender!,
          ).timeout(const Duration(seconds: 8));
        }

        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set({'onboardingStep': OnboardingSteps.profile}, SetOptions(merge: true));
      } catch (_) {
        // Even if Firestore slow/fails → continue navigation
      }

      if (!mounted) return;

      setSelectedGender(_selectedGender!);

      AppNavigator.pushReplacementNamed(
        context,
        AppRoutes.profileSetup,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Connection issue. Try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        backgroundColor: Colors.transparent,
        title: const Text(AppText.appName),
      ),
      body: GlobalBackground(
        child: SafeArea(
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
                                  // ── STEP 2: textPrimary → onBackground ──────
                                  color: colorScheme.onBackground,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _genderLocked
                                    ? 'Your gender is set and cannot be changed'
                                    : 'Select your gender to continue',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  // ── STEP 2: textSecondary → onSurfaceVariant ─
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 32),
                              _GenderCard(
                                label: 'Female',
                                icon: Icons.female,
                                isSelected: _selectedGender == 'female',
                                onTap: _genderLocked
                                    ? () {}
                                    : () => _onGenderTap('female'),
                              ),
                              const SizedBox(height: 20),
                              _GenderCard(
                                label: 'Male',
                                icon: Icons.male,
                                isSelected: _selectedGender == 'male',
                                onTap: _genderLocked
                                    ? () {}
                                    : () => _onGenderTap('male'),
                              ),
                              const SizedBox(height: 32),
                            ],
                          ),
                        ),
                      ),

                      // ── STEP 6: Premium bottom panel matching Interests screen ─
                      ClipRect(
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                          child: Container(
                            padding: const EdgeInsets.only(top: 12, bottom: 4),
                            decoration: BoxDecoration(
                              color: colorScheme.surface
                                  .withOpacity(isDark ? 0.85 : 0.95),
                              border: Border(
                                top: BorderSide(
                                  color: colorScheme.outlineVariant
                                      .withOpacity(0.30),
                                  width: 1,
                                ),
                              ),
                            ),
                            child: AnimatedBuilder(
                              animation: _buttonController,
                              builder: (context, child) {
                                final isDisabled =
                                    _selectedGender == null || _isLoading;
                                return Opacity(
                                  opacity: _buttonOpacityAnimation.value *
                                      (isDisabled ? 0.6 : 1.0),
                                  child: Transform.scale(
                                    scale: _buttonScaleAnimation.value,
                                    child: PremiumCTAButton(
                                      label: _isLoading
                                          ? 'Loading...'
                                          : AppText.continueText,
                                      expanded: true,
                                      onPressed:
                                          isDisabled ? null : _handleContinue,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),
                      if (!_genderLocked)
                        FadeTransition(
                          opacity: _fadeAnimation,
                          child: Text(
                            'Gender cannot be changed after you continue.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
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
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _GenderCard — STEP 3–5 applied
// ─────────────────────────────────────────────────────────────────────────────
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
    final colorScheme = theme.colorScheme;

    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(AppUI.r20),
      child: AnimatedBuilder(
        animation: _selectionController,
        builder: (context, child) {
          final isSelected = _selectionController.value > 0.5;

          // ── Scale pop (unchanged logic) ──────────────────────────────────
          final scaleProgress =
              (_selectionController.value * 2).clamp(0.0, 1.0);
          final scale = isSelected
              ? (scaleProgress < 1.0
                  ? 0.98 +
                      (0.02 * Curves.easeOut.transform(scaleProgress))
                  : 1.0)
              : 1.0;

          // ── STEP 3: Background surface ───────────────────────────────────
          final backgroundTint = isSelected
              ? colorScheme.primary.withOpacity(0.12)
              : colorScheme.surfaceVariant;

          // ── STEP 3: Border ───────────────────────────────────────────────
          final borderColor = Color.lerp(
            colorScheme.outlineVariant,
            colorScheme.primary.withOpacity(0.30),
            _selectionController.value,
          )!;
          final borderWidth = 1.0 + (0.5 * _selectionController.value);

          // ── STEP 3: Icon color ───────────────────────────────────────────
          final iconColor = isSelected
              ? colorScheme.primary
              : colorScheme.onSurfaceVariant;

          final textWeight =
              isSelected ? FontWeight.w600 : FontWeight.w500;

          // ── STEP 4: Premium depth shadow ─────────────────────────────────
          final shadowOpacity =
              isSelected ? 0.12 : 0.04;
          final blurRadius = isSelected ? 14.0 : 10.0;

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
                // ── STEP 4: shadow uses colorScheme.shadow ───────────────
                boxShadow: [
                  BoxShadow(
                    color: colorScheme.shadow.withOpacity(shadowOpacity),
                    blurRadius: blurRadius,
                    offset: const Offset(0, 2),
                  ),
                ],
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
                        // ── STEP 3: text uses onSurface ──────────────────
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                  FadeTransition(
                    opacity: _checkIconAnimation,
                    child: Icon(
                      Icons.check_circle,
                      size: 20,
                      color: colorScheme.primary,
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