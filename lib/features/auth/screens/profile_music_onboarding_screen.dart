import 'dart:async';
import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/config/dev_flags.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/navigation/app_transitions.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/profile_music_card.dart';
import '../../../features/music/screens/music_picker_screen.dart';
import '../../../features/profile/models/profile_model.dart';

/// Premium profile music onboarding screen.
/// 
/// Optional step in onboarding flow.
/// Allows users to select a profile song that plays when their profile appears.
/// 
/// Design: Soft gradient background, cinematic typography, premium glass card.
class ProfileMusicOnboardingScreen extends StatefulWidget {
  const ProfileMusicOnboardingScreen({super.key});

  @override
  State<ProfileMusicOnboardingScreen> createState() =>
      _ProfileMusicOnboardingScreenState();
}

class _ProfileMusicOnboardingScreenState
    extends State<ProfileMusicOnboardingScreen> with TickerProviderStateMixin {
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  
  ProfileMusic? _selectedMusic;
  bool _isLoading = false;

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
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: AppUI.curve,
      ),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: AppUI.curve,
      ),
    );
    _entranceController.forward();
    _loadExistingMusic();
    unawaited(_userService.persistOnboardingStep(OnboardingSteps.music));
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  Future<void> _loadExistingMusic() async {
    try {
      final userData = await _userService.getCurrentUserData();
      if (userData != null) {
        // Check both 'music' and 'profileMusic' fields
        final musicMap = userData['music'] as Map<String, dynamic>? ??
            userData['profileMusic'] as Map<String, dynamic>?;
        if (musicMap != null) {
          setState(() {
            _selectedMusic = ProfileMusic.fromMap(musicMap);
          });
        }
      }
    } catch (e) {
      // Ignore errors
    }
  }

  Future<void> _handleChooseSong() async {
    final result = await AppNavigator.pushRoute<Map<String, dynamic>>(
      context,
      AppTransitions.fadeSlide(const MusicPickerScreen()),
    );

    if (result != null && mounted) {
      // Convert from music picker format to ProfileMusic
      final music = ProfileMusic(
        trackId: result['trackId'] ?? '',
        title: result['title'] ?? '',
        artist: result['artist'] ?? '',
        previewUrl: result['previewUrl'] ?? '',
        imageUrl: result['imageUrl'],
        startMs: result['startMs'],
        durationMs: result['durationMs'],
        addedAt: result['addedAt'] != null
            ? DateTime.parse(result['addedAt'])
            : DateTime.now(),
      );

      setState(() {
        _selectedMusic = music;
      });

      // Save to Firestore
      await _saveMusic(music);
    }
  }

  Future<void> _saveMusic(ProfileMusic music) async {
    try {
      final user = _authService.currentUser;
      if (user == null) return;

      // UserService.updateProfileMusic expects ProfileMusic from profile_model
      // which is what we already have
      await _userService.updateProfileMusic(music);
    } catch (e) {
      // Silent error handling
    }
  }

  Future<void> _handleRemoveMusic() async {
    setState(() {
      _selectedMusic = null;
    });

    try {
      final user = _authService.currentUser;
      if (user == null) return;

      // Remove music from Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({
        'music': FieldValue.delete(),
        'profileMusic': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      // Silent error handling
    }
  }

  Future<void> _handleContinue() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final user = _authService.currentUser;
      if (user == null) {
        throw Exception('No authenticated user');
      }

      // Update onboarding step to complete (or next step)
      // Music selection is optional, so we move to home
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({
        'onboardingStep': OnboardingSteps.interests,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (mounted) {
        if (DevFlags.disableFaceVerification) {
          AppNavigator.pushReplacementNamed(context, AppRoutes.interests);
        } else {
          AppNavigator.pushReplacementNamed(
            context,
            AppRoutes.faceVerificationTransition,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Future<void> _handleSkip() async {
    await _handleContinue();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final headingColor =
        isDark ? Colors.white.withOpacity(0.95) : AppThemeKit.textPrimary;
    final subtitleColor = isDark ? Colors.white70 : AppThemeKit.textSecondary;
    final skipForegroundColor =
        isDark ? Colors.white70 : AppThemeKit.textPrimary;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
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
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: SlideTransition(
              position: _slideAnimation,
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 32,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 20),
                          // Premium heading
                          Text(
                            'Choose your profile song',
                            style: AppThemeKit.headlineLarge(context).copyWith(
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
                              color: headingColor,
                              letterSpacing: -0.5,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Subtitle
                          Text(
                            'This plays when your profile appears',
                            style: AppThemeKit.bodyLarge(context).copyWith(
                              fontSize: 16,
                              color: subtitleColor,
                              letterSpacing: 0.2,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 40),
                          // Premium music card
                          ProfileMusicCard(
                            music: _selectedMusic,
                            onChooseSong: _handleChooseSong,
                            onChangeSong: _handleChooseSong,
                            onRemoveSong: _selectedMusic != null
                                ? _handleRemoveMusic
                                : null,
                          ),
                          const SizedBox(height: 24),
                          // Optional note
                          Text(
                            'Optional • You can change this anytime',
                            textAlign: TextAlign.center,
                            style: AppThemeKit.bodySmall(context).copyWith(
                              color: AppThemeKit.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Bottom buttons
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        // Continue button
                        PremiumCTAButton(
                          label: _isLoading ? 'Loading...' : 'Continue',
                          onPressed: _isLoading ? null : _handleContinue,
                        ),
                        const SizedBox(height: 12),
                        // Skip button
                        TextButton(
                          onPressed: _isLoading ? null : _handleSkip,
                          style: TextButton.styleFrom(
                            foregroundColor: skipForegroundColor,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppThemeKit.spacingMD,
                              vertical: AppThemeKit.spacingSM,
                            ),
                          ),
                          child: const Text(
                            'Skip for now',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

