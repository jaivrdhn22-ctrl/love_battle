import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/creating_universe_overlay.dart';
import '../../../shared/widgets/amor_loader.dart';
import '../models/soulmate_questions.dart';

class SoulmateQuestionsScreen extends StatefulWidget {
  const SoulmateQuestionsScreen({super.key});

  @override
  State<SoulmateQuestionsScreen> createState() => _SoulmateQuestionsScreenState();
}

class _SoulmateQuestionsScreenState extends State<SoulmateQuestionsScreen>
    with TickerProviderStateMixin {
  final UserService _userService = UserService();
  final AuthService _authService = AuthService();
  
  int _currentQuestionIndex = 0;
  final Map<String, int> _answers = {};
  bool _isSaving = false;
  bool _isChecking = true;
  bool _showCreatingUniverseOverlay = false;
  double _previousProgress = 0.0;
  
  // Animation controllers for smooth transitions
  late AnimationController _questionAnimationController;
  late Animation<double> _questionFadeAnimation;
  late Animation<Offset> _questionSlideAnimation;
  late AnimationController _progressAnimationController;
  late AnimationController _countAnimationController;
  late Animation<double> _countFadeAnimation;
  late Animation<Offset> _countSlideAnimation;

  List<SoulmateQuestion> get _questions => SoulmateQuestions.questions;
  SoulmateQuestion get _currentQuestion => _questions[_currentQuestionIndex];
  bool get _isLastQuestion => _currentQuestionIndex == _questions.length - 1;
  double get _progress => (_currentQuestionIndex + 1) / _questions.length;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _checkIfAlreadyCompleted();
  }

  void _initializeAnimations() {
    // Question transition animation - slow, intentional, premium
    _questionAnimationController = AnimationController(
      duration: const Duration(milliseconds: 450),
      vsync: this,
    );
    _questionFadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _questionAnimationController,
      curve: Curves.easeOutCubic,
    ));
    _questionSlideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _questionAnimationController,
      curve: Curves.easeOutCubic,
    ));

    // Progress bar animation - smooth and premium
    _progressAnimationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    // Question count animation
    _countAnimationController = AnimationController(
      duration: const Duration(milliseconds: 350),
      vsync: this,
    );
    _countFadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _countAnimationController,
      curve: Curves.easeOutCubic,
    ));
    _countSlideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _countAnimationController,
      curve: Curves.easeOutCubic,
    ));

    // Initialize previous progress
    _previousProgress = 0.0;

    // Start animations
    _questionAnimationController.forward();
    _progressAnimationController.forward();
    _countAnimationController.forward();
  }

  @override
  void dispose() {
    _questionAnimationController.dispose();
    _progressAnimationController.dispose();
    _countAnimationController.dispose();
    super.dispose();
  }

  /// Check onboarding step - routing is handled by main.dart
  /// This screen only shows if onboardingStep == 'questions'
  Future<void> _checkIfAlreadyCompleted() async {
    try {
      final userData = await _userService.getCurrentUserData();
      if (userData != null) {
        final step = userData['onboardingStep'] ?? 'gender';
        
        // If onboarding is completed, redirect to home
        // Routing is controlled by onboardingStep (single source of truth)
        if (step != 'questions' && step != 'gender' && step != 'profile' && step != 'interests') {
          if (mounted) {
            final gender = userData['gender']?.toString() ?? 'female';
            AppNavigator.pushReplacementNamed(
              context,
              AppRoutes.home,
              arguments: gender,
            );
            return;
          }
        }
      }
    } catch (e) {
      // Fail-safe: continue showing questionnaire on error
      if (kDebugMode) {
        debugPrint('[SoulmateQuestionsScreen] Error checking completion: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isChecking = false;
        });
      }
    }
  }

  Future<void> _handleAnswer(int answer) async {
    // Record answer (0 for optionA, 1 for optionB)
    _answers[_currentQuestion.id] = answer;

    // If last question, show overlay and save/navigate
    if (_isLastQuestion) {
      setState(() {
        _showCreatingUniverseOverlay = true;
      });
      await _saveAnswersAndComplete();
      return;
    }

    // Animate transition to next question
    await Future.wait([
      _questionAnimationController.reverse(),
      _countAnimationController.reverse(),
    ]);
    
    if (mounted) {
      // Update previous progress before changing question index
      _previousProgress = _progress;
      
      setState(() {
        _currentQuestionIndex++;
      });
      
      // Animate progress bar
      _progressAnimationController.reset();
      _progressAnimationController.forward();
      
      // Animate question and count fade in
      _questionAnimationController.forward();
      _countAnimationController.forward();
    }
  }

  Future<void> _saveAnswersAndComplete() async {
    final user = _authService.currentUser;
    if (user == null) {
      _showError('No authenticated user');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      await _userService.saveSoulmateAnswers(user.uid, _answers);
      
      // saveSoulmateAnswers() already sets q_completed and onboardingStep
      // Set flags for first Home visit
      final userDoc = _userService.currentUserDoc;
      if (userDoc != null) {
        await userDoc.set({
          'home_seen': false, // Will be set to true on first Home visit
          'game_unlocked': false, // Will be set to true on first Home visit
        }, SetOptions(merge: true));
      }

      // DO NOT write soulmate count to Firestore - it's a derived, read-only UI value
      // Count is calculated on-the-fly using SoulmateGameAvailabilityService.getSoulmateCount()

      if (!mounted) return;
      
      // Navigate to home with user's gender (first time)
      final userData = await _userService.getCurrentUserData();
      if (!mounted) return;
      
      final gender = userData?['gender']?.toString() ?? 'female';
      
      if (mounted) {
        // Navigate to optional music onboarding screen
        AppNavigator.pushReplacementNamed(
          context,
          AppRoutes.profileMusicOnboarding,
        );
      }
    } catch (e) {
      if (mounted) {
        _showError('Failed to save answers: ${e.toString()}');
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final screenHeight = MediaQuery.of(context).size.height;
    final availableHeight = screenHeight - MediaQuery.of(context).padding.top - MediaQuery.of(context).padding.bottom;

    // Show loading while checking if already completed
    if (_isChecking) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: const Center(child: AmorLoader(fullScreen: true)),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppUI.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              // Progress bar - subtle and elegant
              Padding(
                padding: const EdgeInsets.only(top: AppUI.md + 4),
                child: _buildProgressBar(),
              ),
              const SizedBox(height: AppUI.sm),

              // Question count with fade/slide animation - calm and secondary
              FadeTransition(
                opacity: _countFadeAnimation,
                child: SlideTransition(
                  position: _countSlideAnimation,
                  child: Text(
                    '${_currentQuestionIndex + 1} / ${_questions.length}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                      fontSize: 13,
                      letterSpacing: 0.2,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              SizedBox(height: AppUI.md),

              // Question + answers block - shifted upward for better vertical balance
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Question text with animation - emotionally central and dominant
                    FadeTransition(
                      opacity: _questionFadeAnimation,
                      child: SlideTransition(
                        position: _questionSlideAnimation,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppUI.xs),
                          child: Text(
                            _currentQuestion.question,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              height: 1.4,
                              fontSize: 26,
                              letterSpacing: -0.3,
                              color: AppColors.textPrimary,
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 5,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: availableHeight * 0.06),

                    // Option A button
                    _buildAnswerCard(
                      key: ValueKey('${_currentQuestion.id}_optionA'),
                      label: _currentQuestion.optionA,
                      answerIndex: 0,
                      onPressed: _isSaving ? null : () => _handleAnswer(0),
                    ),
                    const SizedBox(height: AppUI.md),

                    // Option B button
                    _buildAnswerCard(
                      key: ValueKey('${_currentQuestion.id}_optionB'),
                      label: _currentQuestion.optionB,
                      answerIndex: 1,
                      onPressed: _isSaving ? null : () => _handleAnswer(1),
                    ),
                  ],
                ),
              ),

              // Bottom spacing - respect safe area
              SizedBox(height: bottomPadding > 0 ? bottomPadding : AppUI.sm),
                ],
              ),
            ),
          ),
          if (_showCreatingUniverseOverlay)
            const CreatingUniverseOverlay(),
        ],
      ),
    );
  }

  Widget _buildProgressBar() {
    // Use stored previous progress for smooth animation
    final currentProgress = _progress;
    
    return AnimatedBuilder(
      animation: _progressAnimationController,
      builder: (context, child) {
        final animatedProgress = _previousProgress + 
            (currentProgress - _previousProgress) * _progressAnimationController.value;
        
        return ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: animatedProgress,
            minHeight: 6,
            backgroundColor: AppColors.surfaceVariant.withValues(alpha: 0.8),
            valueColor: AlwaysStoppedAnimation<Color>(
              AppColors.primary.withValues(alpha: 0.85),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAnswerCard({
    Key? key,
    required String label,
    required int answerIndex,
    required VoidCallback? onPressed,
  }) {
    return _AnswerCard(
      key: key,
      label: label,
      onPressed: onPressed,
    );
  }
}

/// Premium choice card for answer options
/// Designed with soft interactions and calm aesthetics
class _AnswerCard extends StatefulWidget {
  const _AnswerCard({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  State<_AnswerCard> createState() => _AnswerCardState();
}

class _AnswerCardState extends State<_AnswerCard>
    with SingleTickerProviderStateMixin {
  bool _isPressed = false;
  bool _isSelected = false;
  late AnimationController _scaleController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 250),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.onPressed == null) return;
    
    setState(() {
      _isSelected = true;
    });
    
    // Smooth animation: scale down then up with selection highlight
    _scaleController.forward().then((_) {
      _scaleController.reverse();
    });
    
    // Call handler immediately - selected state will persist until widget rebuilds
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.onPressed != null;

    return GestureDetector(
      onTapDown: isEnabled ? (_) => setState(() => _isPressed = true) : null,
      onTapUp: isEnabled ? (_) => setState(() => _isPressed = false) : null,
      onTapCancel: isEnabled ? () => setState(() => _isPressed = false) : null,
      onTap: _handleTap,
      child: AnimatedBuilder(
        animation: _scaleController,
        builder: (context, child) {
          // Smooth scale feedback on press - gentle and elegant
          final scale = _isPressed ? 0.98 : _scaleAnimation.value;
          
          return Transform.scale(
            scale: scale,
            child: child!,
          );
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(
            minHeight: 62,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppUI.lg,
            vertical: AppUI.md + 6,
          ),
          decoration: BoxDecoration(
            // Smooth color transition: soft white → primary
            color: _isSelected
                ? AppColors.primary
                : (isEnabled 
                    ? AppColors.surface 
                    : AppColors.surfaceVariant.withValues(alpha: 0.4)),
            borderRadius: BorderRadius.circular(AppUI.r24),
            border: Border.all(
              color: _isSelected
                  ? AppColors.primary
                  : (isEnabled 
                      ? AppColors.border.withValues(alpha: 0.85)
                      : AppColors.border.withValues(alpha: 0.5)),
              width: _isSelected ? 2.0 : 1.75,
            ),
            // Premium elevation - feels tappable and alive
            boxShadow: _isSelected
                ? [
                    // Selected state: clear emphasis with primary glow
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.28),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                      spreadRadius: -2,
                    ),
                  ]
                : (isEnabled
                    ? [
                        // Unselected state: subtle depth with soft shadow
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null),
          ),
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: _isSelected
                    ? AppColors.onPrimary
                    : (isEnabled 
                        ? AppColors.textPrimary 
                        : AppColors.textDisabled),
                height: 1.35,
                letterSpacing: 0.2,
              ),
              child: Text(
                widget.label,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

