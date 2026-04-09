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

/// Phone Flow Polish
/// Phone number entry: labels above input, thin border 1.2, radius 16
/// Lavender 40% only on Continue focus ring
/// OTP screen: softened borders (0.8 width, 0.5 opacity), AMOR brand pink focus (0.12 opacity),
/// resend link de-emphasized (smaller, lower opacity), calm and reassuring feel
class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen>
    with SingleTickerProviderStateMixin, SafeStateResetMixin {
  final TextEditingController _phoneController = TextEditingController();
  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes =
      List.generate(6, (_) => FocusNode());
  final AuthService _authService = AuthService();
  bool _showOTP = false;
  bool _isResending = false;
  bool _isLoading = false;

  @override
  bool get isLoadingActive => _isLoading;

  @override
  void resetLoadingState() {
    setState(() {
      _isLoading = false;
    });
  }

  String? _verificationId;
  String? _errorMessage;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _fadeController.forward();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    for (var controller in _otpControllers) {
      controller.dispose();
    }
    for (var node in _otpFocusNodes) {
      node.dispose();
    }
    _fadeController.dispose();
    _authService.isHandlingOtpFlow = false;
    super.dispose();
  }

  String get _otpCode => _otpControllers.map((c) => c.text).join();

  Future<void> _handlePhoneSubmit() async {
    if (_phoneController.text.length != 10) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    _authService.isHandlingOtpFlow = true;

    try {
      final verificationId = await _authService.sendOTP(_phoneController.text);

      if (mounted) {
        setState(() {
          _verificationId = verificationId;
          _showOTP = true;
          _isLoading = false;
        });
        Future.delayed(const Duration(milliseconds: 100), () {
          _otpFocusNodes[0].requestFocus();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleResendOTP() async {
    setState(() {
      _isResending = true;
      _errorMessage = null;
    });

    try {
      final verificationId =
          await _authService.sendOTP(_phoneController.text);
      if (mounted) {
        setState(() {
          _verificationId = verificationId;
          _isResending = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
          _isResending = false;
        });
      }
    }
  }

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

  Future<void> _handleContinue() async {
    if (!_showOTP) {
      if (_phoneController.text.length == 10) {
        await _handlePhoneSubmit();
      }
      return;
    }

    if (_otpCode.length != 6) return;

    if (_verificationId == null) {
      setState(() {
        _errorMessage = 'Please request a new verification code';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      _authService.isHandlingOtpFlow = true;

      await _authService.verifyOTP(_verificationId!, _otpCode);

      if (FirebaseAuth.instance.currentUser == null) {
        _authService.isHandlingOtpFlow = false;
        return;
      }

      if (mounted) {
        AppNavigator.pushReplacementNamed(
          context,
          AppRoutes.emailVerification,
        );
      }
    } catch (e) {
      _authService.isHandlingOtpFlow = false;

      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
          for (var controller in _otpControllers) {
            controller.clear();
          }
        });
      }
    }
  }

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
          onPressed: () => AppNavigator.pop(context),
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
                            'We\'ll send you a verification code',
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
                            validator: _errorMessage != null && !_showOTP
                                ? (_) => _errorMessage
                                : null,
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
                        ] else ...[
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
                            style: textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 32),
                          // ── OTP digit boxes ──────────────────────────────────
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(6, (index) {
                              return Container(
                                width: 48,
                                height: 56,
                                margin: EdgeInsets.only(
                                  right: index < 5 ? 8 : 0,
                                ),
                                child: TextField(
                                  controller: _otpControllers[index],
                                  focusNode: _otpFocusNodes[index],
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  maxLength: 1,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  // ✅ STEP 2 — fully theme-driven text colour
                                  style: textTheme.titleLarge?.copyWith(
                                    color: colorScheme.onSurface,
                                    fontWeight: FontWeight.w600,
                                    height: 1.0,
                                    letterSpacing: 0.0,
                                  ),
                                  cursorColor: colorScheme.primary,
                                  decoration: InputDecoration(
                                    counterText: '',
                                    contentPadding: EdgeInsets.zero,
                                    // Thin outline using theme colours —
                                    // no fill override so ThemeData controls bg
                                    border: OutlineInputBorder(
                                      borderRadius:
                                          BorderRadius.circular(16),
                                      borderSide: BorderSide(
                                        color: colorScheme.outlineVariant,
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius:
                                          BorderRadius.circular(16),
                                      borderSide: BorderSide(
                                        color: colorScheme.outlineVariant,
                                        width: 0.8,
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius:
                                          BorderRadius.circular(16),
                                      borderSide: BorderSide(
                                        color: colorScheme.primary
                                            .withOpacity(0.6),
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
                                          offset: _otpControllers[index]
                                              .text
                                              .length),
                                    );
                                  },
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 16),
                          if (_errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: AppThemeKit.errorText(context),
                              ),
                            ),
                          // Resend — de-emphasised
                          TextButton(
                            onPressed:
                                _isResending ? null : _handleResendOTP,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppThemeKit.spacingMD,
                                vertical: AppThemeKit.spacingSM,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              _isResending
                                  ? 'Sending...'
                                  : AppText.resendOTP,
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant
                                    .withOpacity(0.5),
                                fontWeight: FontWeight.w300,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 48),
                        // Continue button
                        Builder(
                          builder: (context) {
                            if (_showOTP) {
                              return ListenableBuilder(
                                listenable:
                                    Listenable.merge(_otpControllers),
                                builder: (context, _) {
                                  final isValid = _otpCode.length == 6;
                                  return PremiumCTAButton(
                                    label: _isLoading
                                        ? 'Verifying...'
                                        : AppText.continueText,
                                    expanded: true,
                                    onPressed: (isValid && !_isLoading)
                                        ? _handleContinue
                                        : null,
                                  );
                                },
                              );
                            } else {
                              return ValueListenableBuilder<
                                  TextEditingValue>(
                                valueListenable: _phoneController,
                                builder: (context, value, child) {
                                  final isValid =
                                      value.text.length == 10;
                                  return PremiumCTAButton(
                                    label: _isLoading
                                        ? 'Sending...'
                                        : AppText.continueText,
                                    expanded: true,
                                    onPressed: (isValid && !_isLoading)
                                        ? _handleContinue
                                        : null,
                                  );
                                },
                              );
                            }
                          },
                        ),
                        const SizedBox(height: 20),
                        if (!_showOTP)
                          TextButton(
                            onPressed: () => AppNavigator.pop(context),
                            style: TextButton.styleFrom(
                              foregroundColor: colorScheme.onSurfaceVariant
                                  .withOpacity(0.6),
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
                                color: colorScheme.onSurfaceVariant
                                    .withOpacity(0.6),
                              ),
                            ),
                          ),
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
}

// ─────────────────────────────────────────────────────────────────────────────
// _SoftenedTextField
// ─────────────────────────────────────────────────────────────────────────────

/// Softened text field wrapper — fully theme-driven, zero local color overrides.
/// ThemeData.inputDecorationTheme drives fill, background, and border colours
/// so this widget works correctly in both light and dark mode automatically.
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
          // ✅ STEP 1 — text colour from theme, never hardcoded
          style: textTheme.bodyLarge?.copyWith(
            color: colorScheme.onSurface,
          ),
          cursorColor: colorScheme.primary,
          decoration: InputDecoration(
            hintText: hintText,
            // ✅ STEP 1 — hint colour from theme
            hintStyle: textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            prefixText: prefixText,
            prefixIcon: prefixIcon,
            counterText: maxLength != null ? '' : null,
            // ✅ STEP 1 — NO filled / fillColor / border overrides here.
            //    ThemeData.inputDecorationTheme owns all of that, which
            //    ensures the surface adapts correctly in dark mode.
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