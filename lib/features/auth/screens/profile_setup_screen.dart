import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/utils/safe_state_reset_mixin.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/app_textfield.dart';
import '../../../shared/widgets/buttons.dart';

class ProfileBasicsScreen extends StatefulWidget {
  const ProfileBasicsScreen({super.key});

  @override
  State<ProfileBasicsScreen> createState() => _ProfileBasicsScreenState();
}

class _ProfileBasicsScreenState extends State<ProfileBasicsScreen>
    with TickerProviderStateMixin, SafeStateResetMixin {
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _courseController = TextEditingController();
  final _branchController = TextEditingController();
  final _yearController = TextEditingController();
  final _ageController = TextEditingController();
  final _aboutController = TextEditingController();
  
  bool _isLoading = false;

  @override
  bool get isLoadingActive => _isLoading;

  @override
  void resetLoadingState() {
    setState(() {
      _isLoading = false;
    });
  }
  String? _userEmail;
  String? _userGender;

  late AnimationController _entranceController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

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
    _loadUserData();
  }


  Future<void> _loadUserData() async {
    final user = _authService.currentUser;
    if (user != null) {
      setState(() {
        _userEmail = user.email;
        // Extract name from email (before @) and capitalize first letter
        String extractedName = '';
        if (user.email != null && user.email!.isNotEmpty) {
          final emailParts = user.email!.split('@');
          if (emailParts.isNotEmpty && emailParts[0].isNotEmpty) {
            final namePart = emailParts[0];
            // Capitalize first letter
            extractedName = namePart[0].toUpperCase() + 
                           (namePart.length > 1 ? namePart.substring(1) : '');
          }
        }
        _nameController.text = extractedName;
      });

      // Load existing user data
      try {
        final userData = await _userService.getCurrentUserData();
        if (userData != null) {
          setState(() {
            // Only override name if it exists in Firestore, otherwise keep email-extracted name
            if (userData['name'] != null && userData['name'].toString().isNotEmpty) {
              _nameController.text = userData['name'].toString();
            }
            _userGender = userData['gender']?.toString();
            _courseController.text = userData['course']?.toString() ?? '';
            _branchController.text = userData['branch']?.toString() ?? '';
            _yearController.text = userData['year']?.toString() ?? '';
            _ageController.text = userData['age']?.toString() ?? '';
            _aboutController.text = userData['about']?.toString() ?? '';
          });
        }
      } catch (e) {
        // Ignore errors, start fresh
      }
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _nameController.dispose();
    _courseController.dispose();
    _branchController.dispose();
    _yearController.dispose();
    _ageController.dispose();
    _aboutController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) {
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

      // Save basic profile info (without photos)
      await _userService.saveProfileSetup(
        uid: user.uid,
        name: _nameController.text.trim().isNotEmpty 
            ? _nameController.text.trim() 
            : 'User',
        email: _userEmail ?? '',
        gender: _userGender ?? 'female',
        photos: [], // Photos will be added in next screen
        course: _courseController.text.trim(),
        branch: _branchController.text.trim(),
        year: _yearController.text.trim(),
        age: _ageController.text.trim(),
        about: _aboutController.text.trim(),
        interests: [], // Interests removed from this step
      );

      // Update onboarding step to interests
      await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .set({'onboardingStep': 'interests'}, SetOptions(merge: true));

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        // Navigate to premium photo upload screen
        AppNavigator.pushNamed(
          context,
          AppRoutes.photoUploadPremium,
        );
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Failed to save profile: ${e.toString()}');
        setState(() {
          _isLoading = false;
        });
      }
    }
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
      backgroundColor: Theme.of(context).colorScheme.background,
      extendBody: true,
      extendBodyBehindAppBar: true,
      body: SafeArea(
        child: Container(
          decoration: BoxDecoration(
            // Discover theme: Soft romantic pink gradient
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                context.colors.background,
                Theme.of(context).brightness == Brightness.dark
                    ? context.colors.background.withOpacity(0.96)
                    : const Color(0xFFFDEFF3),
              ],
            ),
          ),
          child: Stack(
            children: [
            // Floating light blobs for depth (matching Discover theme)
            Positioned(
              top: -50,
              right: -50,
              width: 200,
              height: 200,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppThemeKit.rosePink.withOpacity(0.15),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -80,
              left: -80,
              width: 250,
              height: 250,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppThemeKit.lavender.withOpacity(0.12),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Form(
                key: _formKey,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 20),

                          // STEP 6: Fixed heading text color — adaptive onBackground
                          Text(
                            'Create your AMOR profile ✨',
                            style: TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).colorScheme.onBackground,
                              letterSpacing: -0.8,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // STEP 5: Fixed subtitle text color — adaptive onSurfaceVariant
                          Text(
                            'This is how your soulmate will see you first',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w400,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              letterSpacing: 0.3,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 48),

                          // Name - Glassmorphism card with enhanced spacing
                          _buildGlassInputCard(
                        child: AppTextField(
                          controller: _nameController,
                          labelText: 'Name',
                          hintText: 'Enter your name',
                          textCapitalization: TextCapitalization.words,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Name is required';
                            }
                            return null;
                          },
                        ),
                      ),
                          const SizedBox(height: 24),

                          // Course - Glassmorphism card
                          _buildGlassInputCard(
                        child: AppTextField(
                          controller: _courseController,
                          labelText: 'Course',
                          hintText: 'e.g., B.Tech, MBA, BBA',
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Course is required';
                            }
                            return null;
                          },
                        ),
                      ),
                          const SizedBox(height: 24),

                          // Branch - Glassmorphism card
                          _buildGlassInputCard(
                        child: AppTextField(
                          controller: _branchController,
                          labelText: 'Branch',
                          hintText: 'e.g., CSE, ECE, MBA',
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Branch is required';
                            }
                            return null;
                          },
                        ),
                      ),
                          const SizedBox(height: 24),

                          // Year - Glassmorphism card
                          _buildGlassInputCard(
                        child: AppTextField(
                          controller: _yearController,
                          labelText: 'Year',
                          hintText: 'e.g., 1st Year, 2nd Year, 3rd Year',
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Year is required';
                            }
                            return null;
                          },
                        ),
                      ),
                          const SizedBox(height: 24),

                          // Age - Glassmorphism card
                          _buildGlassInputCard(
                        child: AppTextField(
                          controller: _ageController,
                          labelText: 'Age',
                          hintText: 'e.g., 20',
                          keyboardType: TextInputType.number,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Age is required';
                            }
                            final age = int.tryParse(value.trim());
                            if (age == null || age < 16 || age > 100) {
                              return 'Please enter a valid age';
                            }
                            return null;
                          },
                        ),
                      ),
                          const SizedBox(height: 24),

                          // About Me - Premium bio box
                          _buildGlassInputCard(
                        child: AppTextField(
                          controller: _aboutController,
                          labelText: 'About me',
                          hintText: 'Write something attractive about yourself…',
                          maxLines: 4,
                        ),
                      ),
                          const SizedBox(height: 72),

                          // Continue Button - Premium gradient with glow
                          PremiumCTAButton(
                        label: _isLoading ? 'Saving...' : 'Continue',
                        onPressed: _isLoading ? null : _saveProfile,
                            showGradient: true,
                          ),
                          const SizedBox(height: AppUI.md),

                          // Micro-text below button
                          Center(
                        child: Text(
                          'Takes less than 30 seconds',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            // STEP 5: Adaptive secondary text color
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                            letterSpacing: 0.2,
                            ),
                          ),
                          ),
                          const SizedBox(height: AppUI.lg),
                        ],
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
  }

  Widget _buildGlassInputCard({required Widget child}) {
    // Resolve brightness once for the whole card build
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: Container(
              decoration: BoxDecoration(
                // STEP 1: Adaptive glass background
                // Dark  → translucent surface (no white bleed)
                // Light → classic frosted white
                color: isDark
                    ? Theme.of(context).colorScheme.surface.withOpacity(0.35)
                    : Colors.white.withOpacity(0.7),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppThemeKit.rosePink.withOpacity(0.2),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppThemeKit.rosePink.withOpacity(0.15),
                    blurRadius: 24,
                    spreadRadius: 0,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    // STEP 3: Deeper shadow in dark mode for perceptible depth
                    color: isDark
                        ? Colors.black.withOpacity(0.4)
                        : Colors.black.withOpacity(0.05),
                    blurRadius: 16,
                    spreadRadius: 0,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                  child: Container(
                    decoration: BoxDecoration(
                      // STEP 2: Subtler inner edge in dark mode
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withOpacity(0.06)
                            : Colors.white.withOpacity(0.12),
                        width: 1,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Theme(
                        data: Theme.of(context).copyWith(
                          inputDecorationTheme: InputDecorationTheme(
                            // STEP 5: Adaptive label color
                            labelStyle: TextStyle(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                            ),
                            // STEP 5: Adaptive hint color
                            hintStyle: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant
                                  .withOpacity(0.6),
                              fontSize: 15,
                            ),
                            fillColor: Colors.transparent,
                            // STEP 4: Remove filled:true — prevents opaque fill
                            // that breaks glass transparency in dark mode
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide(
                                color: AppThemeKit.rosePink.withOpacity(0.15),
                                width: 1,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide(
                                color: AppThemeKit.rosePink.withOpacity(0.15),
                                width: 1,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide(
                                color: AppThemeKit.rosePink.withOpacity(0.6),
                                width: 2.5,
                              ),
                            ),
                            errorBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide(
                                color: AppThemeKit.error.withOpacity(0.6),
                                width: 1.5,
                              ),
                            ),
                            focusedErrorBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide(
                                color: AppThemeKit.error.withOpacity(0.7),
                                width: 2.5,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 20,
                            ),
                            errorStyle: TextStyle(
                              color: AppThemeKit.error,
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                          textSelectionTheme: TextSelectionThemeData(
                            cursorColor: AppThemeKit.rosePink,
                            selectionColor: AppThemeKit.rosePink.withOpacity(0.3),
                            selectionHandleColor: AppThemeKit.rosePink,
                          ),
                        ),
                        child: DefaultTextStyle(
                          style: TextStyle(
                            // STEP 5: Adaptive primary text color
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                          ),
                          child: child!,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      child: child,
    );
  }

}