import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_text.dart';
import '../../../core/constants/app_ui.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/widgets/app_button.dart';

class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final List<TextEditingController> _otpControllers = List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes = List.generate(6, (_) => FocusNode());
  final AuthService _authService = AuthService();
  bool _showOTP = false;
  bool _isResending = false;
  bool _isLoading = false;
  String? _verificationId;
  String? _errorMessage;

  @override
  void dispose() {
    _phoneController.dispose();
    for (var controller in _otpControllers) {
      controller.dispose();
    }
    for (var node in _otpFocusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  String get _otpCode => _otpControllers.map((c) => c.text).join();

  Future<void> _handlePhoneSubmit() async {
    if (_phoneController.text.length < 10) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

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
    if (_showOTP && _otpCode.length == 6) {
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
        await _authService.verifyOTP(_verificationId!, _otpCode);
        
        if (mounted) {
          // Navigate to email verification
          Navigator.pushNamed(context, AppRoutes.emailVerification);
        }
      } catch (e) {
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
    } else if (!_showOTP && _phoneController.text.length >= 10) {
      await _handlePhoneSubmit();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        title: const Text(AppText.verification),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppUI.lg),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 24),
                    if (!_showOTP) ...[
                      Text(
                        AppText.enterPhoneNumber,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'We\'ll send you a verification code',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 32),
                      TextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        enabled: !_isLoading,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(10),
                        ],
                        decoration: InputDecoration(
                          labelText: AppText.phoneNumber,
                          hintText: '9876543210',
                          prefixIcon: const Icon(Icons.phone_rounded),
                          prefixText: '+91 ',
                          errorText: _errorMessage,
                        ),
                        onSubmitted: (_) => _handlePhoneSubmit(),
                      ),
                      if (_errorMessage != null && !_showOTP)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            _errorMessage!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ),
                    ] else ...[
                      Text(
                        AppText.enterOTP,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Enter the 6-digit code sent to\n+91 ${_phoneController.text}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 32),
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
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              decoration: InputDecoration(
                                counterText: '',
                                filled: true,
                                fillColor: theme.colorScheme.surface,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: theme.colorScheme.outlineVariant,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: theme.colorScheme.outlineVariant,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: theme.colorScheme.primary,
                                    width: 2,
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
                              onSubmitted: (_) {
                                if (index < 5) {
                                  _otpFocusNodes[index + 1].requestFocus();
                                }
                              },
                              onEditingComplete: () {
                                if (index < 5 && _otpControllers[index].text.isNotEmpty) {
                                  _otpFocusNodes[index + 1].requestFocus();
                                }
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
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ),
                      TextButton(
                        onPressed: _isResending ? null : _handleResendOTP,
                        child: Text(
                          _isResending ? 'Sending...' : AppText.resendOTP,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 32),
                    Builder(
                      builder: (context) {
                        if (_showOTP) {
                          return ListenableBuilder(
                            listenable: Listenable.merge(_otpControllers),
                            builder: (context, _) {
                              final isValid = _otpCode.length == 6;
                              return AppButton(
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
                              final isValid = value.text.length >= 10;
                              return AppButton(
                                label: _isLoading ? 'Sending...' : AppText.continueText,
                                expanded: true,
                                onPressed: (isValid && !_isLoading) ? _handleContinue : null,
                              );
                            },
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    if (!_showOTP)
                      TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                        },
                        child: Text(
                          AppText.cancel,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

