import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_text.dart';
import '../../../core/theme/theme.dart';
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

class _VerificationScreenState extends State<VerificationScreen> with SingleTickerProviderStateMixin, SafeStateResetMixin {
  final TextEditingController _phoneController = TextEditingController();
  final List<TextEditingController> _otpControllers = List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes = List.generate(6, (_) => FocusNode());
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
    // Simple, subtle fade-in for main content group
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
    // 🔹 Clear OTP flow handling flag when screen is disposed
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

    // 🔹 Set OTP flow handling flag before sendOTP() to prevent iOS navigation reset
    _authService.isHandlingOtpFlow = true;

    try {
      final verificationId = await _authService.sendOTP(_phoneController.text);
      
      if (mounted) {
        setState(() {
          _verificationId = verificationId;
          _showOTP = true;
          _isLoading = false;
        });
        // Auto-focus first OTP box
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
      final verificationId = await _authService.sendOTP(_phoneController.text);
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
    // 🔒 HARD GUARD: Block continue without OTP verification
    if (!_showOTP) {
      // Phone number entered but OTP not sent - must send OTP first
      if (_phoneController.text.length == 10) {
        await _handlePhoneSubmit();
      }
      return;
    }

    // OTP screen - require full 6-digit code
    if (_otpCode.length != 6) {
      return;
    }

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
      // 🔹 Set OTP flow handling flag before verification
      _authService.isHandlingOtpFlow = true;

      await _authService.verifyOTP(_verificationId!, _otpCode);
      
      // 🔒 HARD GUARD: Block navigation if user is not authenticated
      if (FirebaseAuth.instance.currentUser == null) {
        _authService.isHandlingOtpFlow = false;
        return;
      }
      
      if (mounted) {
        // ✅ Using pushReplacementNamed to remove VerificationScreen from stack
        AppNavigator.pushReplacementNamed(
          context,
          AppRoutes.emailVerification,
        );
      }
    } catch (e) {
      // 🔹 Clear OTP flow flag on error
      _authService.isHandlingOtpFlow = false;
      
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
          // Clear OTP fields on error
          for (var controller in _otpControllers) {
            controller.clear();
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        title: Text(
          AppText.verification,
          style: AppThemeKit.bodyMedium(context).copyWith(
            color: AppThemeKit.textSecondary,
            fontWeight: FontWeight.w400,
          ),
        ),
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, size: 20),
          color: AppThemeKit.textPrimary,
          onPressed: () => AppNavigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppThemeKit.spacingXL),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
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
                          style: AppThemeKit.headlineSmall(context).copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'We\'ll send you a verification code',
                          textAlign: TextAlign.center,
                          style: AppThemeKit.bodyMedium(context).copyWith(
                            color: AppThemeKit.textSecondary,
                            fontWeight: FontWeight.w300,
                          ),
                        ),
                        const SizedBox(height: 40),
                        // Phone number input with softened visual emphasis
                        _SoftenedTextField(
                          controller: _phoneController,
                          labelText: AppText.phoneNumber,
                          hintText: '9876543210',
                          keyboardType: TextInputType.phone,
                          validator: _errorMessage != null && !_showOTP
                              ? (_) => _errorMessage
                              : null,
                          prefixText: '+91 ',
                          prefixIcon: const Icon(Icons.phone_rounded, size: 20, color: AppThemeKit.textSecondary),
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
                        style: AppThemeKit.headlineSmall(context).copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Enter the 6-digit code sent to\n+91 ${_phoneController.text}',
                        textAlign: TextAlign.center,
                        style: AppThemeKit.bodyMedium(context).copyWith(
                          color: AppThemeKit.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 32),
                      // OTP digit cards with softened, calm styling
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
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF000000), // Solid near-black for maximum legibility
                                height: 1.0, // Tight line height for proper centering
                                letterSpacing: 0.0, // No letter spacing for crisp digits
                              ),
                              decoration: InputDecoration(
                                counterText: '',
                                filled: true,
                                fillColor: AppThemeKit.surface,
                                contentPadding: EdgeInsets.zero, // Remove padding to ensure proper centering
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(AppThemeKit.radius16),
                                  borderSide: BorderSide(
                                    color: AppThemeKit.border.withOpacity(0.5),
                                    width: 0.8,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(AppThemeKit.radius16),
                                  borderSide: BorderSide(
                                    color: AppThemeKit.border.withOpacity(0.5),
                                    width: 0.8,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(AppThemeKit.radius16),
                                  borderSide: BorderSide(
                                    color: AppThemeKit.rosePink.withOpacity(0.12),
                                    width: 0.8,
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
                                _otpControllers[index].selection = TextSelection.fromPosition(
                                  TextPosition(offset: _otpControllers[index].text.length),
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
                      // Resend link - de-emphasized, optional feel
                      TextButton(
                        onPressed: _isResending ? null : _handleResendOTP,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppThemeKit.spacingMD,
                            vertical: AppThemeKit.spacingSM,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          _isResending ? 'Sending...' : AppText.resendOTP,
                          style: AppThemeKit.bodySmall(context).copyWith(
                            color: AppThemeKit.textSecondary.withOpacity(0.5),
                            fontWeight: FontWeight.w300,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                    // Increased breathing space above button so it feels inevitable, not rushed
                    const SizedBox(height: 48),
                    // Continue button with lavender focus ring
                    Builder(
                      builder: (context) {
                        if (_showOTP) {
                          return ListenableBuilder(
                            listenable: Listenable.merge(_otpControllers),
                            builder: (context, _) {
                              final isValid = _otpCode.length == 6;
                              return PremiumCTAButton(
                                label: _isLoading ? 'Verifying...' : AppText.continueText,
                                expanded: true,
                                onPressed: (isValid && !_isLoading) ? _handleContinue : null,
                              );
                            },
                          );
                        } else {
                          return ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _phoneController,
                            builder: (context, value, child) {
                              final isValid = value.text.length == 10;
                              return PremiumCTAButton(
                                label: _isLoading ? 'Sending...' : AppText.continueText,
                                expanded: true,
                                onPressed: (isValid && !_isLoading) ? _handleContinue : null,
                              );
                            },
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 20),
                    if (!_showOTP)
                      // Reduced emphasis on Cancel - lower contrast and size
                      TextButton(
                        onPressed: () => AppNavigator.pop(context),
                        style: TextButton.styleFrom(
                          foregroundColor: AppThemeKit.textSecondary.withOpacity(0.6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppThemeKit.spacingMD,
                            vertical: AppThemeKit.spacingSM,
                          ),
                        ),
                        child: Text(
                          AppText.cancel,
                          style: AppThemeKit.bodyMedium(context).copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w300,
                            color: AppThemeKit.textSecondary.withOpacity(0.6),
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
    );
  }
}

/// Softened text field wrapper to reduce visual emphasis
/// Uses gentler borders and reduced icon prominence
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (labelText != null) ...[
          Text(
            labelText!,
            style: AppThemeKit.labelMedium(context).copyWith(
              color: AppThemeKit.textSecondary,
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
              ? [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(maxLength)]
              : null,
          style: AppThemeKit.bodyMedium(context),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: AppThemeKit.placeholderText(context),
            prefixText: prefixText,
            prefixIcon: prefixIcon,
            counterText: maxLength != null ? '' : null,
            filled: true,
            fillColor: AppThemeKit.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppThemeKit.radius16),
              borderSide: BorderSide(
                color: AppThemeKit.border.withOpacity(0.6),
                width: 1.0, // Softer than default 1.2
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppThemeKit.radius16),
              borderSide: BorderSide(
                color: AppThemeKit.border.withOpacity(0.6),
                width: 1.0,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppThemeKit.radius16),
              borderSide: BorderSide(
                color: AppThemeKit.rosePink.withOpacity(0.17), // Gentle focus feedback with AMOR brand pink
                width: 1.0,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppThemeKit.radius16),
              borderSide: BorderSide(
                color: AppThemeKit.error,
                width: 1.0,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppThemeKit.radius16),
              borderSide: BorderSide(
                color: AppThemeKit.error,
                width: 1.0,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppThemeKit.spacingMD,
              vertical: AppThemeKit.spacingMD,
            ),
            errorStyle: AppThemeKit.errorText(context),
          ),
        ),
      ],
    );
  }
}