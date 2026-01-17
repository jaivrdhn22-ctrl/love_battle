import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/data/dummy_data.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/buttons.dart';

class InterestsScreen extends StatefulWidget {
  const InterestsScreen({super.key});

  @override
  State<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends State<InterestsScreen>
    with TickerProviderStateMixin {
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();

  final Set<String> _selectedInterests = {};
  bool _isLoading = false;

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
    _ctaScaleController.value = 1.0; // Start at normal scale
    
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
            // Initialize animations for pre-selected interests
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
      controller.value = 1.0; // Pre-selected chips are already at full scale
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

  /// Converts a string to Title Case (e.g., "man vs wild" -> "Man Vs Wild")
  String _toTitleCase(String text) {
    if (text.isEmpty) return text;
    return text.split(' ').map((word) {
      if (word.isEmpty) return word;
      return word[0].toUpperCase() + word.substring(1).toLowerCase();
    }).join(' ');
  }

  void _toggleInterest(String interest) {
    // Normalize interest to Title Case
    final normalizedInterest = _toTitleCase(interest.trim());
    final wasSelected = _selectedInterests.contains(normalizedInterest);
    
    final previousCanComplete = _canComplete;
    
    setState(() {
      if (wasSelected) {
        _selectedInterests.remove(normalizedInterest);
        _chipControllers[normalizedInterest]?.reverse();
      } else {
        _selectedInterests.add(normalizedInterest);
        // Initialize animation controller if needed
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
    
    // Trigger CTA scale animation when transitioning from disabled to enabled
    if (!previousCanComplete && _canComplete) {
      _ctaScaleController.forward(from: 0.0).then((_) {
        _ctaScaleController.reverse();
      });
    }
  }

  bool get _canComplete => _selectedInterests.length >= 3;

  Future<void> _completeProfile() async {
    if (!_canComplete) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final user = _authService.currentUser;
      if (user == null) {
        throw Exception('No authenticated user');
      }

      // Get existing user data
      final userData = await _userService.getCurrentUserData();
      if (userData == null) {
        throw Exception('User data not found');
      }

      // Update interests in Firestore
      final userDoc = _userService.currentUserDoc;
      if (userDoc != null) {
        await userDoc.set({
          'interests': _selectedInterests.toList(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      if (mounted) {
        // Check if questionnaire needs to be shown (for new users)
        final updatedUserData = await _userService.getCurrentUserData();
        if (!mounted) return;
        
        final homeSeen = updatedUserData?['home_seen'] ?? false;
        
        if (homeSeen == false) {
          // New user: navigate to questionnaire
          // Set q_completed=false to ensure questionnaire shows
          if (userDoc != null) {
            await userDoc.set({
              'q_completed': false,
            }, SetOptions(merge: true));
          }
          if (!mounted) return;
          Navigator.pushReplacementNamed(
            context,
            AppRoutes.soulmateQuestions,
          );
        } else {
          // Returning user: navigate to universe page
          if (!mounted) return;
          Navigator.pushReplacementNamed(
            context,
            AppRoutes.universe,
          );
        }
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
    
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(AppUI.r24),
              topRight: Radius.circular(AppUI.r24),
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
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Title
              Text(
                'Add your interest',
                style: AppThemeKit.headlineSmall.copyWith(
                  fontSize: 22,
                ),
              ),
              const SizedBox(height: AppUI.lg),
              // TextField
              TextField(
                controller: controller,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                maxLength: 24,
                decoration: InputDecoration(
                  hintText: 'e.g. Street photography',
                  hintStyle: AppThemeKit.placeholderText,
                  counterText: '',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppUI.r16),
                    borderSide: const BorderSide(
                      color: AppColors.border,
                      width: 1.2,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppUI.r16),
                    borderSide: const BorderSide(
                      color: AppColors.border,
                      width: 1.2,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppUI.r16),
                    borderSide: const BorderSide(
                      color: AppColors.primary,
                      width: 1.2,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppUI.md,
                    vertical: AppUI.md,
                  ),
                ),
                style: AppThemeKit.bodyMedium,
              ),
              const SizedBox(height: AppUI.lg),
              // Add button
              Container(
                decoration: BoxDecoration(
                  color: AppColors.primary,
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
                          Navigator.of(context).pop();
                        }
                        // Check if interest already exists (predefined or custom)
                        // If exists in predefined list or already selected, just toggle it
                        if (kInterestOptions.contains(normalizedInterest) || 
                            _selectedInterests.contains(normalizedInterest)) {
                          // Interest already exists - auto-select existing chip
                          if (!_selectedInterests.contains(normalizedInterest)) {
                            _toggleInterest(normalizedInterest);
                          }
                        } else {
                          // New interest - add it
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
                          style: AppThemeKit.bodyMedium.copyWith(
                            color: AppColors.onPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(height: MediaQuery.of(context).viewInsets.bottom > 0 ? AppUI.md : 0),
            ],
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
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: AppColors.background,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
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
                          style: AppThemeKit.headlineMedium.copyWith(
                            fontSize: 28,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: AppUI.xs),
                        Text(
                          'Choose at least 3 things you genuinely enjoy',
                          style: AppThemeKit.subtitle.copyWith(
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: AppUI.md),
                        // Step indicator
                        Text(
                          'Step 2 of 2',
                          style: AppThemeKit.caption.copyWith(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppUI.xl + AppUI.sm),

                        // Interest Chips
                        Wrap(
                          spacing: AppUI.md,
                          runSpacing: AppUI.md + 5, // Increased vertical spacing between rows
                          children: [
                            // Predefined interests
                            ...kInterestOptions.map((interest) {
                              final isSelected = _selectedInterests.contains(interest);
                              return _buildInterestChip(
                                interest: interest,
                                isSelected: isSelected,
                                onTap: () => _toggleInterest(interest),
                              );
                            }),
                            // Custom interests (already added)
                            ..._selectedInterests
                                .where((i) => !kInterestOptions.contains(i))
                                .map((interest) {
                              final isSelected = true;
                              return _buildInterestChip(
                                interest: interest,
                                isSelected: isSelected,
                                onTap: () => _toggleInterest(interest),
                              );
                            }),
                            // "Add your own" chip
                            _buildAddCustomChip(
                              onTap: _showAddCustomInterestSheet,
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
            
            // Fixed button at bottom
            Container(
              padding: EdgeInsets.only(
                left: AppUI.lg,
                right: AppUI.lg,
                top: AppUI.md + AppUI.xs, // Increased spacing above CTA
                bottom: MediaQuery.of(context).padding.bottom + AppUI.md,
              ),
              decoration: BoxDecoration(
                color: AppColors.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, -2),
                  ),
                ],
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
                        style: AppThemeKit.caption.copyWith(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  AnimatedOpacity(
                    duration: AppUI.fast,
                    opacity: _canComplete ? 1.0 : 0.6, // Gentle opacity transition
                    child: ScaleTransition(
                      scale: _ctaScaleAnimation,
                      child: PremiumCTAButton(
                        label: _isLoading
                            ? 'Saving...'
                            : _canComplete
                                ? 'Complete Profile'
                                : 'Select at least 3',
                        onPressed: (_isLoading || !_canComplete) ? null : _completeProfile,
                        showGradient: false,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInterestChip({
    required String interest,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    // Get or create animation controller for this chip
    if (!_chipControllers.containsKey(interest)) {
      final controller = AnimationController(
        duration: AppUI.fast,
        vsync: this,
      );
      _chipControllers[interest] = controller;
      if (isSelected) {
        controller.value = 1.0;
      }
    }
    
    final animationController = _chipControllers[interest]!;
    final scaleAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(
        parent: animationController,
        curve: AppUI.curve,
      ),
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
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.15)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(AppUI.r20),
            border: Border.all(
              color: isSelected
                  ? AppColors.primary.withValues(alpha: 0.3)
                  : AppColors.border,
              width: 1.2,
            ),
          ),
          child: Text(
            interest,
            style: AppThemeKit.bodyMedium.copyWith(
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected
                  ? AppColors.primary // Text color indicates selection
                  : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAddCustomChip({
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppUI.fast,
        curve: AppUI.curve,
        padding: const EdgeInsets.symmetric(
          horizontal: AppUI.md,
          vertical: 8, // Slightly reduced height
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppUI.r20),
        ),
        child: CustomPaint(
          painter: _DashedBorderPainter(
            color: AppColors.border,
            strokeWidth: 1.2,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.add_rounded,
                size: 19,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: AppUI.xs),
              Text(
                'Add your own',
                style: AppThemeKit.bodyMedium.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Custom painter for dashed border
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
      ..color = color.withValues(alpha: 0.75)
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width, size.height),
          const Radius.circular(AppUI.r20),
        ),
      );

    final dashPath = _getDashedPath(path, _dashWidth, _dashSpace);
    canvas.drawPath(dashPath, paint);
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
