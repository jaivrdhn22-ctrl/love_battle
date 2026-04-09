import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/data/dummy_data.dart';
import '../../../core/ui/global_background.dart';
import '../../../core/utils/safe_state_reset_mixin.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/buttons.dart';

class InterestsScreen extends StatefulWidget {
  const InterestsScreen({super.key});

  @override
  State<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends State<InterestsScreen>
    with TickerProviderStateMixin, SafeStateResetMixin {
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();

  final Set<String> _selectedInterests = {};
  bool _isLoading = false;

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

  // Animation controllers for chip scale-in effects
  final Map<String, AnimationController> _chipControllers = {};

  // Animation controller for CTA scale feedback
  late AnimationController _ctaScaleController;
  late Animation<double> _ctaScaleAnimation;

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
    _entranceController.forward();

    // Initialize CTA scale animation
    _ctaScaleController = AnimationController(
      duration: AppUI.med,
      vsync: this,
    );
    _ctaScaleAnimation = Tween<double>(
      begin: 1.0,
      end: 1.02,
    ).animate(CurvedAnimation(
      parent: _ctaScaleController,
      curve: AppUI.curve,
    ));
    _ctaScaleController.value = 1.0;

    _loadExistingInterests();
  }

  Future<void> _loadExistingInterests() async {
    try {
      final userData = await _userService.getCurrentUserData();
      if (userData != null && userData['interests'] != null) {
        final existingInterests = List<String>.from(
          (userData['interests'] as List).map((e) => _toTitleCase(e.toString())),
        );
        if (mounted) {
          setState(() {
            _selectedInterests.addAll(existingInterests);
            for (final interest in existingInterests) {
              _initializeChipAnimation(interest);
            }
          });
        }
      }
    } catch (e) {
      // Ignore errors, start fresh
    }
  }

  void _initializeChipAnimation(String interest) {
    if (!_chipControllers.containsKey(interest)) {
      final controller = AnimationController(
        duration: AppUI.fast,
        vsync: this,
      );
      _chipControllers[interest] = controller;
      controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _ctaScaleController.dispose();
    for (final controller in _chipControllers.values) {
      controller.dispose();
    }
    _chipControllers.clear();
    super.dispose();
  }

  String _toTitleCase(String text) {
    if (text.isEmpty) return text;
    return text.split(' ').map((word) {
      if (word.isEmpty) return word;
      return word[0].toUpperCase() + word.substring(1).toLowerCase();
    }).join(' ');
  }

  void _toggleInterest(String interest) {
    final normalizedInterest = _toTitleCase(interest.trim());
    final wasSelected = _selectedInterests.contains(normalizedInterest);

    final previousCanComplete = _canComplete;

    setState(() {
      if (wasSelected) {
        _selectedInterests.remove(normalizedInterest);
        _chipControllers[normalizedInterest]?.reverse();
      } else {
        _selectedInterests.add(normalizedInterest);
        if (!_chipControllers.containsKey(normalizedInterest)) {
          final controller = AnimationController(
            duration: AppUI.fast,
            vsync: this,
          );
          _chipControllers[normalizedInterest] = controller;
        }
        _chipControllers[normalizedInterest]?.forward(from: 0.0);
      }
    });

    if (!previousCanComplete && _canComplete) {
      _ctaScaleController.forward(from: 0.0).then((_) {
        _ctaScaleController.reverse();
      });
    }
  }

  bool get _canComplete => _selectedInterests.length >= 3;

  Future<void> _completeProfile() async {
    if (!_canComplete) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final user = _authService.currentUser;
      if (user == null) throw Exception('No authenticated user');

      final userData = await _userService.getCurrentUserData();
      if (userData == null) throw Exception('User data not found');

      final userDoc = _userService.currentUserDoc;
      if (userDoc != null) {
        await userDoc.set({
          'interests': _selectedInterests.toList(),
          'onboardingStep': 'questions',
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({'interestsCompleted': true});
      }

      if (mounted) {
        if (!mounted) return;
        AppNavigator.pushReplacementNamed(
          context,
          AppRoutes.soulmateQuestions,
        );
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Failed to save interests: ${e.toString()}');
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _showAddCustomInterestSheet() async {
    final controller = TextEditingController();
    // Capture colorScheme before async gap
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    await showModalBottomSheet(
      context: context,
      // ── STEP 6: transparent so our BackdropFilter shows ──
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(AppUI.r24),
            topRight: Radius.circular(AppUI.r24),
          ),
          child: BackdropFilter(
            // ── STEP 6: glass-style blur ──
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              decoration: BoxDecoration(
                // ── STEP 6: colorScheme.surface replaces AppColors.surface ──
                color: colorScheme.surface.withOpacity(
                  Theme.of(context).brightness == Brightness.dark ? 0.88 : 0.97,
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(AppUI.r24),
                  topRight: Radius.circular(AppUI.r24),
                ),
                border: Border(
                  top: BorderSide(
                    // subtle top separator
                    color: colorScheme.outlineVariant.withOpacity(0.4),
                    width: 0.5,
                  ),
                ),
              ),
              padding: EdgeInsets.only(
                left: AppUI.lg,
                right: AppUI.lg,
                top: AppUI.lg,
                bottom: MediaQuery.of(context).viewInsets.bottom + AppUI.lg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Drag handle
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: AppUI.lg),
                      decoration: BoxDecoration(
                        // ── STEP 7: no hardcoded colors ──
                        color: colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  // Title
                  Text(
                    'Add your interest',
                    // ── STEP 2: textTheme replaces AppThemeKit ──
                    style: textTheme.headlineSmall?.copyWith(
                      fontSize: 22,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: AppUI.lg),
                  // TextField
                  TextField(
                    controller: controller,
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 24,
                    // ── STEP 6: textfield colors from colorScheme ──
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      hintText: 'e.g. Street photography',
                      hintStyle: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      counterText: '',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppUI.r16),
                        borderSide: BorderSide(
                          color: colorScheme.outlineVariant,
                          width: 1.2,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppUI.r16),
                        borderSide: BorderSide(
                          color: colorScheme.outlineVariant,
                          width: 1.2,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppUI.r16),
                        borderSide: BorderSide(
                          color: colorScheme.primary,
                          width: 1.2,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppUI.md,
                        vertical: AppUI.md,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppUI.lg),
                  // Add button
                  Container(
                    decoration: BoxDecoration(
                      color: colorScheme.primary,
                      borderRadius: BorderRadius.circular(AppUI.r20),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          final trimmed = controller.text.trim();
                          if (trimmed.isNotEmpty) {
                            final normalizedInterest = _toTitleCase(trimmed);
                            if (context.mounted) {
                              AppNavigator.pop(context);
                            }
                            if (kInterestOptions.contains(normalizedInterest) ||
                                _selectedInterests.contains(normalizedInterest)) {
                              if (!_selectedInterests.contains(normalizedInterest)) {
                                _toggleInterest(normalizedInterest);
                              }
                            } else {
                              _toggleInterest(normalizedInterest);
                            }
                          }
                        },
                        borderRadius: BorderRadius.circular(AppUI.r20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppUI.sm + 2,
                          ),
                          child: Center(
                            child: Text(
                              'Add',
                              style: textTheme.bodyMedium?.copyWith(
                                // ── STEP 8: always onPrimary on primary bg ──
                                color: colorScheme.onPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: MediaQuery.of(context).viewInsets.bottom > 0
                        ? AppUI.md
                        : 0,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // ── STEP 1: colorScheme hoisted at build root ──
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        automaticallyImplyLeading: false,
      ),
      body: GlobalBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Scrollable content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppUI.lg,
                    AppUI.xs,
                    AppUI.lg,
                    AppUI.lg,
                  ),
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Header Section
                          Text(
                            'What are you into?',
                            // ── STEP 2: textTheme replaces AppThemeKit ──
                            style: textTheme.headlineMedium?.copyWith(
                              fontSize: 28,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onBackground,
                            ),
                          ),
                          const SizedBox(height: AppUI.xs),
                          Text(
                            'Choose at least 3 things you genuinely enjoy',
                            style: textTheme.bodyMedium?.copyWith(
                              fontSize: 14,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppUI.md),
                          // Step indicator
                          Text(
                            'Step 2 of 2',
                            style: textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppUI.xl + AppUI.sm),

                          // Interest Chips
                          Wrap(
                            spacing: AppUI.md,
                            runSpacing: AppUI.md + 5,
                            children: [
                              // Predefined interests
                              ...kInterestOptions.map((interest) {
                                final isSelected =
                                    _selectedInterests.contains(interest);
                                return _buildInterestChip(
                                  interest: interest,
                                  isSelected: isSelected,
                                  onTap: () => _toggleInterest(interest),
                                  colorScheme: colorScheme,
                                  textTheme: textTheme,
                                );
                              }),
                              // Custom interests
                              ..._selectedInterests
                                  .where((i) => !kInterestOptions.contains(i))
                                  .map((interest) {
                                return _buildInterestChip(
                                  interest: interest,
                                  isSelected: true,
                                  onTap: () => _toggleInterest(interest),
                                  colorScheme: colorScheme,
                                  textTheme: textTheme,
                                );
                              }),
                              // "Add your own" chip
                              _buildAddCustomChip(
                                onTap: _showAddCustomInterestSheet,
                                colorScheme: colorScheme,
                                textTheme: textTheme,
                              ),
                            ],
                          ),

                          const SizedBox(height: AppUI.xl + AppUI.md),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // ── STEP 3: Glass-style fixed bottom CTA panel ──
              ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                  child: Container(
                    padding: EdgeInsets.only(
                      left: AppUI.lg,
                      right: AppUI.lg,
                      top: AppUI.md + AppUI.xs,
                      bottom: MediaQuery.of(context).padding.bottom + AppUI.md,
                    ),
                    decoration: BoxDecoration(
                      // ── STEP 3: adaptive opacity for dark/light ──
                      color: isDark
                          ? colorScheme.surface.withOpacity(0.85)
                          : colorScheme.surface.withOpacity(0.95),
                      boxShadow: [
                        BoxShadow(
                          // ── STEP 3: shadow from colorScheme ──
                          color: colorScheme.shadow
                              .withOpacity(isDark ? 0.40 : 0.08),
                          blurRadius: 12,
                          offset: const Offset(0, -2),
                        ),
                      ],
                      border: Border(
                        top: BorderSide(
                          color: colorScheme.outlineVariant.withOpacity(0.3),
                          width: 0.5,
                        ),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Helper text above CTA when disabled
                        AnimatedOpacity(
                          duration: AppUI.fast,
                          opacity: _canComplete ? 0.0 : 1.0,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: AppUI.sm),
                            child: Text(
                              'Select at least 3 to continue',
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 12,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                        // ── STEP 8: disabled uses opacity, not color swap ──
                        AnimatedOpacity(
                          duration: AppUI.fast,
                          opacity: _canComplete ? 1.0 : 0.6,
                          child: ScaleTransition(
                            scale: _ctaScaleAnimation,
                            child: PremiumCTAButton(
                              label: _isLoading
                                  ? 'Saving...'
                                  : _canComplete
                                      ? 'Complete Profile'
                                      : 'Select at least 3',
                              onPressed:
                                  (_isLoading || !_canComplete) ? null : _completeProfile,
                              showGradient: false,
                            ),
                          ),
                        ),
                      ],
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

  Widget _buildInterestChip({
    required String interest,
    required bool isSelected,
    required VoidCallback onTap,
    required ColorScheme colorScheme,
    required TextTheme textTheme,
  }) {
    // Get or create animation controller for this chip
    if (!_chipControllers.containsKey(interest)) {
      final controller = AnimationController(
        duration: AppUI.fast,
        vsync: this,
      );
      _chipControllers[interest] = controller;
      if (isSelected) controller.value = 1.0;
    }

    final animationController = _chipControllers[interest]!;
    final scaleAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: animationController, curve: AppUI.curve),
    );

    return GestureDetector(
      onTap: onTap,
      child: ScaleTransition(
        scale: scaleAnimation,
        child: AnimatedContainer(
          duration: AppUI.fast,
          curve: AppUI.curve,
          padding: EdgeInsets.symmetric(
            horizontal: AppUI.md,
            vertical: isSelected ? AppUI.sm + 2 : AppUI.sm,
          ),
          decoration: BoxDecoration(
            // ── STEP 4: surface/selected colors from colorScheme ──
            color: isSelected
                ? colorScheme.primary.withOpacity(0.15)
                : colorScheme.surfaceVariant,
            borderRadius: BorderRadius.circular(AppUI.r20),
            border: Border.all(
              color: isSelected
                  ? colorScheme.primary.withOpacity(0.3)
                  : colorScheme.outlineVariant,
              width: 1.2,
            ),
            // ── STEP 4: subtle elevation shadow ──
            boxShadow: [
              BoxShadow(
                color: colorScheme.shadow.withOpacity(0.05),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Text(
            interest,
            style: textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              // ── STEP 4: text color from colorScheme ──
              color: isSelected
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAddCustomChip({
    required VoidCallback onTap,
    required ColorScheme colorScheme,
    required TextTheme textTheme,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppUI.fast,
        curve: AppUI.curve,
        padding: const EdgeInsets.symmetric(
          horizontal: AppUI.md,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          // ── STEP 5: slightly lower opacity than normal chips ──
          color: colorScheme.surfaceVariant.withOpacity(0.6),
          borderRadius: BorderRadius.circular(AppUI.r20),
        ),
        child: CustomPaint(
          painter: _DashedBorderPainter(
            // ── STEP 5: border from colorScheme ──
            color: colorScheme.outlineVariant,
            strokeWidth: 1.2,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.add_rounded,
                size: 19,
                // ── STEP 5: icon from colorScheme ──
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppUI.xs),
              Text(
                'Add your own',
                style: textTheme.bodyMedium?.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Custom painter for dashed border — unchanged
class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  static const double _dashWidth = 4.0;
  static const double _dashSpace = 3.0;

  _DashedBorderPainter({
    required this.color,
    this.strokeWidth = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withOpacity(0.75)
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width, size.height),
          const Radius.circular(AppUI.r20),
        ),
      );

    canvas.drawPath(_getDashedPath(path, _dashWidth, _dashSpace), paint);
  }

  Path _getDashedPath(Path path, double dashWidth, double dashSpace) {
    final dashPath = Path();
    final metrics = path.computeMetrics();
    for (final metric in metrics) {
      double distance = 0.0;
      while (distance < metric.length) {
        dashPath.addPath(
          metric.extractPath(distance, distance + dashWidth),
          Offset.zero,
        );
        distance += dashWidth + dashSpace;
      }
    }
    return dashPath;
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}