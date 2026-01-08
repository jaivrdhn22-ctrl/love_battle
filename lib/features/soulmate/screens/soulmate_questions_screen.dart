import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../models/soulmate_questions.dart';

class SoulmateQuestionsScreen extends StatefulWidget {
  const SoulmateQuestionsScreen({super.key});

  @override
  State<SoulmateQuestionsScreen> createState() => _SoulmateQuestionsScreenState();
}

class _SoulmateQuestionsScreenState extends State<SoulmateQuestionsScreen> {
  final UserService _userService = UserService();
  final AuthService _authService = AuthService();
  
  int _currentQuestionIndex = 0;
  final Map<String, int> _answers = {};
  bool _isSaving = false;
  bool _isChecking = true;

  List<SoulmateQuestion> get _questions => SoulmateQuestions.questions;
  SoulmateQuestion get _currentQuestion => _questions[_currentQuestionIndex];
  bool get _isLastQuestion => _currentQuestionIndex == _questions.length - 1;
  double get _progress => (_currentQuestionIndex + 1) / _questions.length;

  @override
  void initState() {
    super.initState();
    _checkIfAlreadyCompleted();
  }

  /// Check if questionnaire is already completed
  /// If completed, redirect to home immediately
  Future<void> _checkIfAlreadyCompleted() async {
    try {
      final userData = await _userService.getCurrentUserData();
      if (userData != null) {
        final qCompleted = userData['q_completed'] == true;
        final homeSeen = userData['home_seen'] == true;
        
        // If questionnaire is completed OR home has been seen, redirect to home
        if (qCompleted || homeSeen) {
          if (mounted) {
            final gender = userData['gender']?.toString() ?? 'female';
            Navigator.pushReplacementNamed(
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

    // If last question, save and navigate
    if (_isLastQuestion) {
      await _saveAnswersAndComplete();
      return;
    }

    // Move to next question
    setState(() {
      _currentQuestionIndex++;
    });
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
      
      // Mark questionnaire as completed and set flags for first Home visit
      final userDoc = _userService.currentUserDoc;
      if (userDoc != null) {
        await userDoc.set({
          'q_completed': true,
          'home_seen': false, // Will be set to true on first Home visit
          'game_unlocked': false, // Will be set to true on first Home visit
        }, SetOptions(merge: true));
      }

      // DO NOT write soulmate count to Firestore - it's a derived, read-only UI value
      // Count is calculated on-the-fly using SoulmateGameAvailabilityService.getSoulmateCount()

      if (mounted) {
        // Navigate to home with user's gender (first time)
        final userData = await _userService.getCurrentUserData();
        final gender = userData?['gender']?.toString() ?? 'female';
        
        Navigator.pushReplacementNamed(
          context,
          AppRoutes.home,
          arguments: gender,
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

    // Show loading while checking if already completed
    if (_isChecking) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppUI.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Progress bar
              _buildProgressBar(theme),
              const SizedBox(height: AppUI.xl),

              // Question count
              Text(
                '${_currentQuestionIndex + 1}/${_questions.length}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppUI.xl),

              // Question text
              Expanded(
                child: Center(
                  child: Text(
                    _currentQuestion.question,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),

              const SizedBox(height: AppUI.xl),

              // Option A button (Primary)
              _buildOptionButton(
                label: _currentQuestion.optionA,
                isPrimary: true,
                onPressed: _isSaving ? null : () => _handleAnswer(0),
              ),
              const SizedBox(height: AppUI.md),

              // Option B button (Outlined)
              _buildOptionButton(
                label: _currentQuestion.optionB,
                isPrimary: false,
                onPressed: _isSaving ? null : () => _handleAnswer(1),
              ),

              const SizedBox(height: AppUI.lg),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgressBar(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: _progress,
            minHeight: 8,
            backgroundColor: AppColors.surfaceVariant,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
          ),
        ),
      ],
    );
  }

  Widget _buildOptionButton({
    required String label,
    required bool isPrimary,
    required VoidCallback? onPressed,
  }) {
    if (isPrimary) {
      return ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          padding: const EdgeInsets.symmetric(horizontal: AppUI.lg, vertical: AppUI.lg),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppUI.r16),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          textAlign: TextAlign.center,
        ),
      );
    } else {
      return OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: AppUI.lg, vertical: AppUI.lg),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppUI.r16),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          textAlign: TextAlign.center,
        ),
      );
    }
  }
}

