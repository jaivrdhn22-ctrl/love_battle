import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/theme.dart';

/// Premium Form Field
/// Labels above inputs, border thickness 1.2, rounded radius 16
/// Error text weight 300, placeholder weight 300
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.labelText,
    this.hintText,
    this.keyboardType,
    this.obscureText = false,
    this.onChanged,
    this.validator,
    this.maxLines = 1,
    this.textCapitalization,
    this.prefixText,
    this.prefixIcon,
    this.maxLength,
  });

  final TextEditingController? controller;
  final String? labelText;
  final String? hintText;
  final TextInputType? keyboardType;
  final bool obscureText;
  final ValueChanged<String>? onChanged;
  final String? Function(String?)? validator;
  final int maxLines;
  final TextCapitalization? textCapitalization;
  final String? prefixText;
  final Widget? prefixIcon;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Label above input
        if (labelText != null) ...[
          Text(
            labelText!,
            style: AppThemeKit.labelMedium(context),
          ),
          const SizedBox(height: AppThemeKit.spacingSM),
        ],
        // Input field
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          onChanged: onChanged,
          validator: validator,
          maxLines: maxLines,
          maxLength: maxLength,
          textCapitalization: textCapitalization ?? TextCapitalization.none,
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
                color: AppThemeKit.border,
                width: AppThemeKit.borderWidth,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppThemeKit.radius16),
              borderSide: BorderSide(
                color: AppThemeKit.border,
                width: AppThemeKit.borderWidth,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppThemeKit.radius16),
              borderSide: BorderSide(
                color: AppThemeKit.rosePink.withOpacity(0.6),
                width: AppThemeKit.borderWidth,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppThemeKit.radius16),
              borderSide: BorderSide(
                color: AppThemeKit.error,
                width: AppThemeKit.borderWidth,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppThemeKit.radius16),
              borderSide: BorderSide(
                color: AppThemeKit.error,
                width: AppThemeKit.borderWidth,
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


