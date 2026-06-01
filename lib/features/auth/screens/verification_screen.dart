import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_text.dart';
import '../../../core/theme/theme.dart';
import '../../../core/ui/global_background.dart';
import '../../../core/utils/safe_state_reset_mixin.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/widgets/buttons.dart';

// ─────────────────────────────────────────────────────────────────────────────
// VerificationScreen
//
// Production improvements over the original:
//
// [A] RESEND COOLDOWN  — A 30-second countdown Timer prevents resend spam.
//     The button is disabled + shows "Resend in Xs" during the window.
//     On expiry the label reverts to the normal resend text. This directly
//     prevents the "too-many-requests" Firebase error users hit by resending
//     repeatedly when an SMS is slow.
//
// [B] POST-RESEND UX  — After a successful resend: OTP fields are cleared,
//     focus jumps to box 0, error state is reset, and a non-intrusive hint
//     "Use the latest OTP sent to your number" is shown. This prevents users
//     from accidentally submitting a code from the old SMS.
//
// [C] DUPLICATE CONTINUE GUARD  — _isContinuePressed is set to true the
//     moment _handleContinue is called and cleared on error or navigation.
//     This prevents double-tap / fast-tap from firing two verifyOTP calls
//     with the same code, which wastes the code and returns an error.
//
// [D] MOUNTED CHECKS  — Every setState, focus request, and navigation call
//     after an await is now guarded by `if (!mounted) return`.
//
// [E] RESEND PASSES isResend: true  — The screen now calls
//     _authService.sendOTP(phone, isResend: true) so the service can forward
//     the stored resendToken to Firebase, keeping the session open.
//
// [F] COOLDOWN STARTS ON INITIAL SEND  — The 30-second cooldown begins after
//     the first sendOTP succeeds, so the resend button is disabled immediately
//     on the OTP screen. This prevents a first-time "double send" race.
// ─────────────────────────────────────────────────────────────────────────────

class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen>
    with
        SingleTickerProviderStateMixin,
        SafeStateResetMixin,
        WidgetsBindingObserver {
  // ── Controllers & nodes ───────────────────────────────────────────────────

  final TextEditingController _phoneController = TextEditingController();
  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes =
      List.generate(6, (_) => FocusNode());

  // ── Services ──────────────────────────────────────────────────────────────

  final AuthService _authService = AuthService();

  // ── UI state ──────────────────────────────────────────────────────────────

  bool _showOTP = false;
  bool _isLoading = false;

  /// [C] Prevents a second verifyOTP / sendOTP call while one is in flight.
  bool _isContinuePressed = false;

  String? _verificationId;
  String? _errorMessage;

  /// [B] Non-intrusive hint shown after a successful resend.
  String? _resendHint;

  // ── Resend cooldown ───────────────────────────────────────────────────────

  /// [A] Seconds remaining in the resend cooldown window. 0 = button enabled.
  int _resendCooldownSeconds = 0;
  static const int _resendCooldownDuration = 30; // seconds
  Timer? _resendCooldownTimer;

  bool get _isResendOnCooldown => _resendCooldownSeconds > 0;

  // ── Animation ─────────────────────────────────────────────────────────────

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  // ── SafeStateResetMixin ───────────────────────────────────────────────────

  @override
  bool get isLoadingActive => _isLoading;

  @override
  void resetLoadingState() {
    if (mounted) setState(() => _isLoading = false);
  }

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  void _log(String message) {
    if (kDebugMode) debugPrint('[Verification] $message');
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _fadeController.forward();
    unawaited(_restoreOtpSessionIfNeeded());
  }

  Future<void> _restoreOtpSessionIfNeeded() async {
    final snapshot = await _authService.loadOtpFlowSnapshot();
    if (snapshot == null) return;

    await _authService.beginOtpFlow(
      phone: snapshot.phone,
      showOtp: snapshot.showOtp,
    );

    if (!mounted) {
      _log('restore: unmounted after beginOtpFlow');
      return;
    }

    _log(
      'restore: phone=${snapshot.phone} showOtp=${snapshot.showOtp} '
      'hasVerificationId=${snapshot.verificationId != null}',
    );

    setState(() {
      _phoneController.text = snapshot.phone;
      _verificationId = snapshot.verificationId;
      _showOTP = snapshot.showOtp;
      _isLoading = false;
    });

    if (snapshot.showOtp) {
      // [D] Guarded delayed focus
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) _otpFocusNodes[0].requestFocus();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _log('lifecycle: $state mounted=$mounted');
    if (state == AppLifecycleState.resumed &&
        _authService.isHandlingOtpFlow) {
      unawaited(
        _authService.beginOtpFlow(
          phone: _phoneController.text,
          showOtp: _showOTP,
        ),
      );
    }
  }

  Future<void> _leaveVerificationScreen() async {
    await _authService.endOtpFlow();
    if (mounted) AppNavigator.pop(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _phoneController.dispose();
    for (final c in _otpControllers) {
      c.dispose();
    }
    for (final n in _otpFocusNodes) {
      n.dispose();
    }
    _fadeController.dispose();
    // [A] Cancel cooldown timer to avoid setState-after-dispose.
    _resendCooldownTimer?.cancel();
    super.dispose();
  }

  // ── Cooldown helpers ──────────────────────────────────────────────────────

  /// [A] Start (or restart) the 30-second resend cooldown timer.
  void _startResendCooldown() {
    _resendCooldownTimer?.cancel();
    if (!mounted) return;
    setState(() => _resendCooldownSeconds = _resendCooldownDuration);

    _resendCooldownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() {
          _resendCooldownSeconds--;
          if (_resendCooldownSeconds <= 0) {
            timer.cancel();
          }
        });
      },
    );
  }

  // ── OTP field helpers ─────────────────────────────────────────────────────

  String get _otpCode => _otpControllers.map((c) => c.text).join();

  void _handleOTPInput(int index, String value) {
    if (value.isNotEmpty && index < 5) {
      _otpFocusNodes[index + 1].requestFocus();
    }
  }

  void _handleOTPBackspace(int index) {
    if (_otpControllers[index].text.isEmpty && index > 0) {
      _otpFocusNodes[index - 1].requestFocus();
    }
  }

  /// [B] Clear all OTP boxes and focus box 0.
  void _clearOtpFields() {
    for (final c in _otpControllers) {
      c.clear();
    }
    Future.delayed(const Duration(milliseconds: 80), () {
      if (mounted) _otpFocusNodes[0].requestFocus();
    });
  }

  // ── Phone submit ──────────────────────────────────────────────────────────

  Future<void> _handlePhoneSubmit() async {
    if (_phoneController.text.length != 10) return;
    // [C] Guard
    if (_isContinuePressed) return;
    _isContinuePressed = true;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    _log('sendOTP start phone=${_phoneController.text}');

    try {
      // isResend: false — first-time send
      final verificationId =
          await _authService.sendOTP(_phoneController.text, isResend: false);

      if (!mounted) {
        _log('sendOTP done: unmounted');
        return;
      }

      _log(
        'sendOTP done: '
        'verificationId=${verificationId == 'auto-verified' ? 'auto' : 'received'} '
        'currentUser=${FirebaseAuth.instance.currentUser?.uid}',
      );

      if (verificationId == 'auto-verified' &&
          FirebaseAuth.instance.currentUser != null) {
        AppNavigator.pushReplacementNamed(
          context,
          AppRoutes.emailVerification,
        );
        return;
      }

      await _authService.persistOtpProgress(
        phone: _phoneController.text,
        verificationId: verificationId,
        showOtp: true,
      );

      if (!mounted) return;

      setState(() {
        _verificationId = verificationId;
        _showOTP = true;
        _isLoading = false;
      });

      // [F] Cooldown begins immediately after first successful send.
      _startResendCooldown();

      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) _otpFocusNodes[0].requestFocus();
      });
    } catch (e) {
      _log('sendOTP error: $e');
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    } finally {
      // [C] Always release the guard so the user can retry.
      _isContinuePressed = false;
    }
  }

  // ── Resend OTP ─────────────────────────────────────────────────────────────

  Future<void> _handleResendOTP() async {
    // [A] Respect cooldown
    if (_isResendOnCooldown) return;

    setState(() {
      _errorMessage = null;
      _resendHint = null;
    });

    _log('resendOTP start');

    // Disable button optimistically while the network call is in flight.
    // We achieve this by starting the cooldown immediately.
    // If the call fails, the user will need to wait out the cooldown before
    // retrying — this is intentional to prevent rapid Firebase quota burn.
    _startResendCooldown();

    try {
      // [E] isResend: true → AuthService forwards stored resendToken.
      final verificationId = await _authService.sendOTP(
        _phoneController.text,
        isResend: true,
      );

      if (!mounted) return;

      await _authService.persistOtpProgress(
        phone: _phoneController.text,
        verificationId: verificationId,
        showOtp: true,
      );

      if (!mounted) return;

      // [B] Clear fields, refocus, show hint.
      _clearOtpFields();
      setState(() {
        _verificationId = verificationId;
        // [B] Subtle hint so the user knows to use the new SMS, not the old one.
        _resendHint = 'Use the latest OTP sent to your number.';
        _errorMessage = null;
      });

      _log('resendOTP success');
    } catch (e) {
      _log('resendOTP error: $e');
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  // ── Continue / Verify ──────────────────────────────────────────────────────

  Future<void> _handleContinue() async {
    // [C] Prevent double-tap
    if (_isContinuePressed) return;

    if (!_showOTP) {
      if (_phoneController.text.length == 10) {
        await _handlePhoneSubmit();
      }
      return;
    }

    if (_otpCode.length != 6) return;

    // [G] CRITICAL IMMUTABILITY CHECK — Avoids consuming an already authenticated session token.
    if (FirebaseAuth.instance.currentUser != null) {
      _log('_handleContinue blocked: currentUser already authenticated via auto-verify');
      AppNavigator.pushReplacementNamed(
        context,
        AppRoutes.emailVerification,
      );
      return;
    }

    if (_verificationId == null) {
      setState(() {
        _errorMessage = 'Please request a new verification code.';
      });
      return;
    }

    // [C] Lock before the async call.
    _isContinuePressed = true;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _resendHint = null;
    });

    _log('verifyOTP start');

    try {
      await _authService.verifyOTP(_verificationId!, _otpCode);

      if (!mounted) {
        _log('verifyOTP done: unmounted');
        return;
      }

      if (FirebaseAuth.instance.currentUser == null) {
        _log('verifyOTP done: currentUser still null');
        _isContinuePressed = false;
        return;
      }

      _log('verifyOTP success → email verification');
      AppNavigator.pushReplacementNamed(
        context,
        AppRoutes.emailVerification,
      );
      // Note: we intentionally do NOT set _isContinuePressed = false here
      // because navigation has occurred; the widget will be disposed.
    } catch (e) {
      _log('verifyOTP error: $e');
      if (mounted) {
        _clearOtpFields();
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
      // [C] Release lock only on failure.
      _isContinuePressed = false;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        title: Text(
          AppText.verification,
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w400,
          ),
        ),
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, size: 20),
          color: colorScheme.onSurface,
          onPressed: _leaveVerificationScreen,
        ),
      ),
      body: GlobalBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppThemeKit.spacingXL),
                child: ConstrainedBox(
                  constraints:
                      BoxConstraints(minHeight: constraints.maxHeight),
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 24),
                        if (!_showOTP) ...[
                          _buildPhoneSection(colorScheme, textTheme),
                        ] else ...[
                          _buildOtpSection(colorScheme, textTheme),
                        ],
                        const SizedBox(height: 48),
                        _buildContinueButton(),
                        const SizedBox(height: 20),
                        if (!_showOTP) _buildCancelButton(colorScheme, textTheme),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  // ── Phone section ──────────────────────────────────────────────────────────

  Widget _buildPhoneSection(ColorScheme colorScheme, TextTheme textTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppText.enterPhoneNumber,
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall?.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          "We'll send you a verification code",
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w300,
          ),
        ),
        const SizedBox(height: 40),
        _SoftenedTextField(
          controller: _phoneController,
          labelText: AppText.phoneNumber,
          hintText: '9876543210',
          keyboardType: TextInputType.phone,
          prefixText: '+91 ',
          prefixIcon: Icon(
            Icons.phone_rounded,
            size: 20,
            color: colorScheme.onSurfaceVariant,
          ),
          maxLength: 10,
        ),
        if (_errorMessage != null && !_showOTP)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _errorMessage!,
              style: AppThemeKit.errorText(context),
            ),
          ),
      ],
    );
  }

  // ── OTP section ────────────────────────────────────────────────────────────

  Widget _buildOtpSection(ColorScheme colorScheme, TextTheme textTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppText.enterOTP,
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall?.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Enter the 6-digit code sent to\n+91 ${_phoneController.text}',
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 32),

        // ── OTP digit boxes (width scales to avoid horizontal overflow) ───
        LayoutBuilder(
          builder: (context, constraints) {
            const boxCount = 6;
            const maxBoxWidth = 48.0;
            const minBoxWidth = 30.0;
            const maxGap = 8.0;

            var gap = maxGap;
            var boxWidth =
                (constraints.maxWidth - (boxCount - 1) * gap) / boxCount;

            if (boxWidth > maxBoxWidth) {
              boxWidth = maxBoxWidth;
              gap = ((constraints.maxWidth - boxCount * boxWidth) /
                      (boxCount - 1))
                  .clamp(2.0, maxGap);
            }

            for (final candidateGap in [4.0, 2.0]) {
              if (boxWidth >= minBoxWidth) break;
              gap = candidateGap;
              boxWidth =
                  (constraints.maxWidth - (boxCount - 1) * gap) / boxCount;
            }
            boxWidth = boxWidth.clamp(minBoxWidth, maxBoxWidth);
            final boxHeight = boxWidth * (56 / 48);

            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(boxCount, (index) {
                return Container(
                  width: boxWidth,
                  height: boxHeight,
                  margin: EdgeInsets.only(right: index < boxCount - 1 ? gap : 0),
                  child: TextField(
                controller: _otpControllers[index],
                focusNode: _otpFocusNodes[index],
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: 1,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                      height: 1.0,
                      letterSpacing: 0.0,
                    ),
                cursorColor: colorScheme.primary,
                decoration: InputDecoration(
                  counterText: '',
                  contentPadding: EdgeInsets.zero,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide:
                        BorderSide(color: colorScheme.outlineVariant),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: colorScheme.outlineVariant,
                      width: 0.8,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: colorScheme.primary.withOpacity(0.6),
                      width: 1.2,
                    ),
                  ),
                ),
                onChanged: (value) {
                  if (value.isEmpty) {
                    _handleOTPBackspace(index);
                  } else {
                    _handleOTPInput(index, value);
                  }
                },
                onTap: () {
                  _otpControllers[index].selection =
                      TextSelection.fromPosition(
                    TextPosition(
                        offset: _otpControllers[index].text.length),
                  );
                },
              ),
                );
              }),
            );
          },
        ),

        const SizedBox(height: 16),

        // ── Error message ──────────────────────────────────────────────────
        if (_errorMessage != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: AppThemeKit.errorText(context),
            ),
          ),

        // [B] Post-resend hint — subtle, reassuring
        if (_resendHint != null && _errorMessage == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _resendHint!,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant.withOpacity(0.65),
                    fontWeight: FontWeight.w300,
                    fontSize: 12,
                  ),
            ),
          ),

        // [A] Resend button with cooldown label
        _buildResendButton(colorScheme),
      ],
    );
  }

  // ── Resend button ──────────────────────────────────────────────────────────

  Widget _buildResendButton(ColorScheme colorScheme) {
    // [A] Label changes to countdown during cooldown.
    final label = _isResendOnCooldown
        ? 'Resend in ${_resendCooldownSeconds}s'
        : AppText.resendOTP;

    return TextButton(
      onPressed: _isResendOnCooldown ? null : _handleResendOTP,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(
          horizontal: AppThemeKit.spacingMD,
          vertical: AppThemeKit.spacingSM,
        ),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant
                  .withOpacity(_isResendOnCooldown ? 0.35 : 0.5),
              fontWeight: FontWeight.w300,
              fontSize: 12,
            ),
      ),
    );
  }

  // ── Continue button ────────────────────────────────────────────────────────

  Widget _buildContinueButton() {
    if (_showOTP) {
      return ListenableBuilder(
        listenable: Listenable.merge(_otpControllers),
        builder: (context, _) {
          final isValid = _otpCode.length == 6;
          return PremiumCTAButton(
            label: _isLoading ? 'Verifying...' : AppText.continueText,
            expanded: true,
            // [C] Also gate on _isContinuePressed
            onPressed: (isValid && !_isLoading && !_isContinuePressed)
                ? _handleContinue
                : null,
          );
        },
      );
    }

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _phoneController,
      builder: (context, value, _) {
        final isValid = value.text.length == 10;
        return PremiumCTAButton(
          label: _isLoading ? 'Sending...' : AppText.continueText,
          expanded: true,
          // [C] Also gate on _isContinuePressed
          onPressed: (isValid && !_isLoading && !_isContinuePressed)
              ? _handleContinue
              : null,
        );
      },
    );
  }

  // ── Cancel button ──────────────────────────────────────────────────────────

  Widget _buildCancelButton(ColorScheme colorScheme, TextTheme textTheme) {
    return TextButton(
      onPressed: _leaveVerificationScreen,
      style: TextButton.styleFrom(
        foregroundColor: colorScheme.onSurfaceVariant.withOpacity(0.6),
        padding: const EdgeInsets.symmetric(
          horizontal: AppThemeKit.spacingMD,
          vertical: AppThemeKit.spacingSM,
        ),
      ),
      child: Text(
        AppText.cancel,
        style: textTheme.bodyMedium?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w300,
          color: colorScheme.onSurfaceVariant.withOpacity(0.6),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _SoftenedTextField — unchanged, kept verbatim
// ─────────────────────────────────────────────────────────────────────────────

class _SoftenedTextField extends StatelessWidget {
  const _SoftenedTextField({
    this.controller,
    this.labelText,
    this.hintText,
    this.keyboardType,
    this.validator,
    this.prefixText,
    this.prefixIcon,
    this.maxLength,
  });

  final TextEditingController? controller;
  final String? labelText;
  final String? hintText;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final String? prefixText;
  final Widget? prefixIcon;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (labelText != null) ...[
          Text(
            labelText!,
            style: textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppThemeKit.spacingSM),
        ],
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          validator: validator,
          maxLength: maxLength,
          inputFormatters: maxLength != null
              ? [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(maxLength),
                ]
              : null,
          style: textTheme.bodyLarge?.copyWith(
            color: colorScheme.onSurface,
          ),
          cursorColor: colorScheme.primary,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            prefixText: prefixText,
            prefixIcon: prefixIcon,
            counterText: maxLength != null ? '' : null,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
          ),
        ),
      ],
    );
  }
}