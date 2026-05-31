import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

// ─────────────────────────────────────────────────────────────────────────────
// DESIGN TOKENS — single source of truth for this screen
// ─────────────────────────────────────────────────────────────────────────────

class _DS {
  _DS._();

  // Radii
  static const double rProgress = 999;
  static const double rCard = 24;
  static const double rGlow = 32;

  // Durations
  static const Duration dFast = Duration(milliseconds: 220);
  static const Duration dMed = Duration(milliseconds: 380);
  static const Duration dSlow = Duration(milliseconds: 520);
  static const Duration dProgress = Duration(milliseconds: 650);

  // Curves
  static const Curve cStd = Curves.easeOutCubic;
  static const Curve cBounce = Curves.elasticOut;
  static const Curve cSpring = Curves.easeOutBack;

  // Opacity layers
  static const double opBorderLight = 0.12;
  static const double opBorderDark = 0.10;
  static const double opGlowLight = 0.18;
  static const double opGlowDark = 0.30;

  // ── Adaptive palette ──────────────────────────────────────────────────────

  static Color background(bool dark) =>
      dark ? const Color(0xFF0D0D0F) : const Color(0xFFFAFAFC);

  static Color surface(bool dark) =>
      dark ? const Color(0xFF16161A) : Colors.white;

  static Color surfaceElevated(bool dark) =>
      dark ? const Color(0xFF1E1E24) : const Color(0xFFF5F5FA);

  static Color border(bool dark) =>
      dark
          ? Colors.white.withValues(alpha: opBorderDark)
          : Colors.black.withValues(alpha: opBorderLight);

  static Color textPrimary(bool dark) =>
      dark ? const Color(0xFFF2F2F7) : const Color(0xFF0D0D1A);

  static Color textSecondary(bool dark) =>
      dark
          ? const Color(0xFF8E8E9E)
          : const Color(0xFF8E8EA0);

  // ── Gradient system ───────────────────────────────────────────────────────

  /// Cinematic ambient background gradient
  static List<Color> bgGradient(bool dark) => dark
      ? [
          const Color(0xFF0D0D0F),
          const Color(0xFF120D1A),
          const Color(0xFF0D0D0F),
        ]
      : [
          const Color(0xFFFAFAFC),
          const Color(0xFFF5F0FF),
          const Color(0xFFFFF0F6),
          const Color(0xFFFAFAFC),
        ];

  /// Primary → accent gradient (fills selected cards, progress)
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFFFF6B9D), Color(0xFFB06BFF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient primaryGradientHoriz = LinearGradient(
    colors: [Color(0xFFFF6B9D), Color(0xFFB06BFF)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  // ── Shadow system ─────────────────────────────────────────────────────────

  static List<BoxShadow> cardShadowIdle(bool dark) => dark
      ? [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.40),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.20),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ]
      : [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 28,
            offset: const Offset(0, 8),
            spreadRadius: -4,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ];

  static List<BoxShadow> cardShadowSelected(bool dark) => [
        BoxShadow(
          color: const Color(0xFFFF6B9D).withValues(alpha: dark ? 0.38 : 0.28),
          blurRadius: 28,
          offset: const Offset(0, 8),
          spreadRadius: -2,
        ),
        BoxShadow(
          color: const Color(0xFFB06BFF).withValues(alpha: dark ? 0.25 : 0.18),
          blurRadius: 48,
          offset: const Offset(0, 16),
          spreadRadius: -4,
        ),
      ];

  static List<BoxShadow> progressGlow() => [
        BoxShadow(
          color: const Color(0xFFFF6B9D).withValues(alpha: 0.45),
          blurRadius: 12,
          offset: const Offset(0, 2),
          spreadRadius: -1,
        ),
      ];
}

// ─────────────────────────────────────────────────────────────────────────────
// SCREEN
// ─────────────────────────────────────────────────────────────────────────────

class SoulmateQuestionsScreen extends StatefulWidget {
  const SoulmateQuestionsScreen({super.key});

  @override
  State<SoulmateQuestionsScreen> createState() =>
      _SoulmateQuestionsScreenState();
}

class _SoulmateQuestionsScreenState extends State<SoulmateQuestionsScreen>
    with TickerProviderStateMixin {
  // ── Services ────────────────────────────────────────────────────────────
  final UserService _userService = UserService();
  final AuthService _authService = AuthService();

  // ── State ────────────────────────────────────────────────────────────────
  int _currentQuestionIndex = 0;
  final Map<String, int> _answers = {};
  bool _isSaving = false;
  bool _isChecking = true;
  bool _showCreatingUniverseOverlay = false;
  double _previousProgress = 0.0;

  // ── Animation controllers ────────────────────────────────────────────────
  late AnimationController _questionCtrl;
  late Animation<double> _questionFade;
  late Animation<Offset> _questionSlide;
  late Animation<double> _questionScale;

  late AnimationController _progressCtrl;

  late AnimationController _countCtrl;
  late Animation<double> _countFade;
  late Animation<Offset> _countSlide;

  late AnimationController _bgPulseCtrl;
  late Animation<double> _bgPulse;

  // ── Derived ──────────────────────────────────────────────────────────────
  List<SoulmateQuestion> get _questions => SoulmateQuestions.questions;
  SoulmateQuestion get _currentQuestion => _questions[_currentQuestionIndex];
  bool get _isLastQuestion => _currentQuestionIndex == _questions.length - 1;
  double get _progress => (_currentQuestionIndex + 1) / _questions.length;

  // ─────────────────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _initAnimations();
    _checkIfAlreadyCompleted();
    unawaited(_userService.persistOnboardingStep(OnboardingSteps.questions));
  }

  void _initAnimations() {
    // ── Question ──────────────────────────────────────────────────────────
    _questionCtrl = AnimationController(
      duration: _DS.dMed,
      vsync: this,
    );
    _questionFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _questionCtrl, curve: _DS.cStd),
    );
    _questionSlide = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _questionCtrl, curve: _DS.cStd));
    _questionScale = Tween<double>(begin: 0.97, end: 1.0).animate(
      CurvedAnimation(parent: _questionCtrl, curve: _DS.cStd),
    );

    // ── Progress ─────────────────────────────────────────────────────────
    _progressCtrl = AnimationController(
      duration: _DS.dProgress,
      vsync: this,
    );
    _previousProgress = 0.0;

    // ── Count ─────────────────────────────────────────────────────────────
    _countCtrl = AnimationController(
      duration: _DS.dFast,
      vsync: this,
    );
    _countFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _countCtrl, curve: _DS.cStd),
    );
    _countSlide = Tween<Offset>(
      begin: const Offset(0, -0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _countCtrl, curve: _DS.cStd));

    // ── Background ambient pulse ──────────────────────────────────────────
    _bgPulseCtrl = AnimationController(
      duration: const Duration(seconds: 5),
      vsync: this,
    )..repeat(reverse: true);
    _bgPulse = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _bgPulseCtrl, curve: Curves.easeInOut),
    );

    // Kick off entrance
    _questionCtrl.forward();
    _progressCtrl.forward();
    _countCtrl.forward();
  }

  @override
  void dispose() {
    _questionCtrl.dispose();
    _progressCtrl.dispose();
    _countCtrl.dispose();
    _bgPulseCtrl.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Logic (unchanged from original)
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> _checkIfAlreadyCompleted() async {
    try {
      final userData = await _userService.getCurrentUserData();
      if (userData != null) {
        if (userData['q_completed'] == true) {
          if (mounted) {
            final gender = userData['gender']?.toString() ?? 'female';
            AppNavigator.pushNamedAndClearStack(
              context,
              AppRoutes.home,
              arguments: gender,
            );
            return;
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SoulmateQuestionsScreen] Error checking completion: $e');
      }
    } finally {
      if (mounted) setState(() => _isChecking = false);
    }
  }

  Future<void> _handleAnswer(int answer) async {
    _answers[_currentQuestion.id] = answer;

    if (_isLastQuestion) {
      setState(() => _showCreatingUniverseOverlay = true);
      await _saveAnswersAndComplete();
      return;
    }

    // Haptic feedback
    await HapticFeedback.lightImpact();

    await Future.wait([
      _questionCtrl.reverse(),
      _countCtrl.reverse(),
    ]);

    if (mounted) {
      _previousProgress = _progress;
      setState(() => _currentQuestionIndex++);

      _progressCtrl
        ..reset()
        ..forward();
      _questionCtrl.forward();
      _countCtrl.forward();
    }
  }

  Future<void> _saveAnswersAndComplete() async {
    final user = _authService.currentUser;
    if (user == null) {
      _showError('No authenticated user');
      return;
    }
    setState(() => _isSaving = true);

    try {
      await _userService.saveSoulmateAnswers(user.uid, _answers);

      final userDoc = _userService.currentUserDoc;
      if (userDoc != null) {
        await userDoc.set({
          'home_seen': false,
          'game_unlocked': false,
        }, SetOptions(merge: true));
      }

      if (!mounted) return;
      final userData = await _userService.getCurrentUserData();
      if (!mounted) return;

      if (mounted) {
        final gender = userData?['gender']?.toString() ?? 'female';
        AppNavigator.pushNamedAndClearStack(
          context,
          AppRoutes.home,
          arguments: gender,
        );
      }
    } catch (e) {
      if (mounted) {
        _showError('Failed to save answers: ${e.toString()}');
        setState(() => _isSaving = false);
      }
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mq = MediaQuery.of(context);
    final availH = mq.size.height - mq.padding.top - mq.padding.bottom;

    if (_isChecking) {
      return Scaffold(
        backgroundColor: _DS.background(isDark),
        body: const Center(child: AmorLoader(fullScreen: true)),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── 1. Cinematic gradient background ─────────────────────────────
          _CinematicBackground(pulse: _bgPulse, isDark: isDark),

          // ── 2. Main content ───────────────────────────────────────────────
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Progress bar ────────────────────────────────────────
                  const SizedBox(height: 20),
                  _PremiumProgressBar(
                    progress: _progress,
                    previousProgress: _previousProgress,
                    animationController: _progressCtrl,
                    isDark: isDark,
                  ),
                  const SizedBox(height: 10),

                  // ── Question count ──────────────────────────────────────
                  FadeTransition(
                    opacity: _countFade,
                    child: SlideTransition(
                      position: _countSlide,
                      child: Text(
                        '${_currentQuestionIndex + 1} of ${_questions.length}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.6,
                          color: _DS.textSecondary(isDark),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),

                  // ── Question + cards ────────────────────────────────────
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(height: availH * 0.02),

                        // Hero question text
                        FadeTransition(
                          opacity: _questionFade,
                          child: SlideTransition(
                            position: _questionSlide,
                            child: ScaleTransition(
                              scale: _questionScale,
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: Text(
                                  _currentQuestion.question,
                                  style: TextStyle(
                                    fontSize: 27,
                                    fontWeight: FontWeight.w700,
                                    height: 1.38,
                                    letterSpacing: -0.5,
                                    color: _DS.textPrimary(isDark),
                                  ),
                                  textAlign: TextAlign.center,
                                  maxLines: 6,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                        ),

                        SizedBox(height: availH * 0.055),

                        // Option A
                        _PremiumAnswerCard(
                          key: ValueKey('${_currentQuestion.id}_A'),
                          label: _currentQuestion.optionA,
                          onPressed: _isSaving ? null : () => _handleAnswer(0),
                          isDark: isDark,
                        ),
                        const SizedBox(height: 14),

                        // Option B
                        _PremiumAnswerCard(
                          key: ValueKey('${_currentQuestion.id}_B'),
                          label: _currentQuestion.optionB,
                          onPressed: _isSaving ? null : () => _handleAnswer(1),
                          isDark: isDark,
                        ),

                        SizedBox(height: availH * 0.02),
                      ],
                    ),
                  ),

                  // Bottom safe area
                  SizedBox(
                    height: mq.padding.bottom > 0 ? mq.padding.bottom : 8,
                  ),
                ],
              ),
            ),
          ),

          // ── 3. Overlay ────────────────────────────────────────────────────
          if (_showCreatingUniverseOverlay) const CreatingUniverseOverlay(),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CINEMATIC BACKGROUND
// ─────────────────────────────────────────────────────────────────────────────

class _CinematicBackground extends StatelessWidget {
  const _CinematicBackground({
    required this.pulse,
    required this.isDark,
  });

  final Animation<double> pulse;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pulse,
      builder: (_, __) {
        final t = pulse.value;
        return Container(
          decoration: BoxDecoration(
            // Base
            color: _DS.background(isDark),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Glow orb top-left (pink)
              Positioned(
                top: -80 + (t * 20),
                left: -60 + (t * 12),
                child: _GlowOrb(
                  size: 360,
                  color: isDark
                      ? const Color(0xFFFF6B9D).withValues(alpha: 0.10)
                      : const Color(0xFFFF6B9D).withValues(alpha: 0.13),
                ),
              ),
              // Glow orb bottom-right (lavender)
              Positioned(
                bottom: -100 + (t * -15),
                right: -80 + (t * -10),
                child: _GlowOrb(
                  size: 400,
                  color: isDark
                      ? const Color(0xFFB06BFF).withValues(alpha: 0.10)
                      : const Color(0xFFB06BFF).withValues(alpha: 0.09),
                ),
              ),
              // Centre subtle orb
              Positioned(
                top: MediaQuery.of(context).size.height * 0.35 + (t * 8),
                left: MediaQuery.of(context).size.width * 0.2,
                child: _GlowOrb(
                  size: 200,
                  color: isDark
                      ? const Color(0xFFFF6B9D).withValues(alpha: 0.05)
                      : const Color(0xFFFFB3D1).withValues(alpha: 0.12),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 80, sigmaY: 80),
        child: const SizedBox.expand(),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PREMIUM PROGRESS BAR
// ─────────────────────────────────────────────────────────────────────────────

class _PremiumProgressBar extends StatelessWidget {
  const _PremiumProgressBar({
    required this.progress,
    required this.previousProgress,
    required this.animationController,
    required this.isDark,
  });

  final double progress;
  final double previousProgress;
  final AnimationController animationController;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animationController,
      builder: (context, _) {
        final animated = previousProgress +
            (progress - previousProgress) * animationController.value;

        return LayoutBuilder(
          builder: (context, constraints) {
            final totalWidth = constraints.maxWidth;
            final fillWidth = totalWidth * animated;

            return Container(
              height: 6,
              decoration: BoxDecoration(
                // Glassmorphism track
                borderRadius: BorderRadius.circular(_DS.rProgress),
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.07),
              ),
              child: Stack(
                children: [
                  // Gradient fill
                  AnimatedContainer(
                    duration: Duration.zero,
                    width: fillWidth.clamp(0.0, totalWidth),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(_DS.rProgress),
                      gradient: _DS.primaryGradientHoriz,
                      boxShadow: _DS.progressGlow(),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PREMIUM ANSWER CARD
// ─────────────────────────────────────────────────────────────────────────────

class _PremiumAnswerCard extends StatefulWidget {
  const _PremiumAnswerCard({
    super.key,
    required this.label,
    required this.onPressed,
    required this.isDark,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isDark;

  @override
  State<_PremiumAnswerCard> createState() => _PremiumAnswerCardState();
}

class _PremiumAnswerCardState extends State<_PremiumAnswerCard>
    with SingleTickerProviderStateMixin {
  bool _isPressed = false;
  bool _isSelected = false;

  late AnimationController _selectCtrl;
  late Animation<double> _scaleAnim;
  late Animation<double> _glowAnim;

  @override
  void initState() {
    super.initState();
    _selectCtrl = AnimationController(
      duration: _DS.dMed,
      vsync: this,
    );
    _scaleAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.965)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.965, end: 1.008)
            .chain(CurveTween(curve: _DS.cSpring)),
        weight: 70,
      ),
    ]).animate(_selectCtrl);

    _glowAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _selectCtrl,
        curve: const Interval(0.3, 1.0, curve: _DS.cStd),
      ),
    );
  }

  @override
  void dispose() {
    _selectCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    if (widget.onPressed == null) return;

    await HapticFeedback.lightImpact();

    setState(() => _isSelected = true);
    _selectCtrl.forward();

    await Future.delayed(_DS.dFast);
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.onPressed != null;
    final isDark = widget.isDark;

    return GestureDetector(
      onTapDown: isEnabled ? (_) => setState(() => _isPressed = true) : null,
      onTapUp: isEnabled ? (_) => setState(() => _isPressed = false) : null,
      onTapCancel: isEnabled ? () => setState(() => _isPressed = false) : null,
      onTap: isEnabled ? _handleTap : null,
      child: AnimatedBuilder(
        animation: _selectCtrl,
        builder: (context, child) {
          final scale = _isPressed ? 0.97 : _scaleAnim.value;
          final glowOpacity = _glowAnim.value;

          return Transform.scale(
            scale: scale,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // ── Glow halo (selected only) ─────────────────────────────
                if (_isSelected)
                  Positioned(
                    top: -8,
                    left: -8,
                    right: -8,
                    bottom: -8,
                    child: Opacity(
                      opacity: glowOpacity,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(_DS.rGlow),
                          gradient: const RadialGradient(
                            colors: [
                              Color(0x30FF6B9D),
                              Color(0x00FF6B9D),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // ── Card surface ──────────────────────────────────────────
                AnimatedContainer(
                  duration: _DS.dMed,
                  curve: _DS.cStd,
                  constraints: const BoxConstraints(minHeight: 64),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 18,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(_DS.rCard),
                    // Selected: gradient; Idle: adaptive surface
                    gradient: _isSelected ? _DS.primaryGradient : null,
                    color: _isSelected
                        ? null
                        : (isEnabled
                            ? _DS.surface(isDark)
                            : _DS.surfaceElevated(isDark)),
                    border: Border.all(
                      color: _isSelected
                          ? const Color(0xFFFF6B9D).withValues(alpha: 0.0)
                          : _DS.border(isDark),
                      width: 1.5,
                    ),
                    boxShadow: _isSelected
                        ? _DS.cardShadowSelected(isDark)
                        : (isEnabled ? _DS.cardShadowIdle(isDark) : null),
                  ),
                  child: Center(
                    child: AnimatedDefaultTextStyle(
                      duration: _DS.dMed,
                      curve: _DS.cStd,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.1,
                        height: 1.35,
                        color: _isSelected
                            ? Colors.white
                            : (isEnabled
                                ? _DS.textPrimary(isDark)
                                : _DS.textSecondary(isDark)),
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
              ],
            ),
          );
        },
      ),
    );
  }
}