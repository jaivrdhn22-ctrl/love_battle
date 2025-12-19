import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Softened pastel colors with reduced saturation
  static const Color primary = Color(0xFFF48FB1); // Soft pink (pastel)
  static const Color primaryDark = Color(0xFFE91E63); // Slightly deeper for contrast
  static const Color primaryLight = Color(0xFFFCE4EC); // Very light pink
  
  static const Color secondary = Color(0xFFCE93D8); // Soft purple (pastel)
  static const Color secondaryDark = Color(0xFFBA68C8); // Slightly deeper
  static const Color secondaryLight = Color(0xFFF3E5F5); // Very light purple
  
  /// Slightly tinted background for a premium, less "flat white" feel.
  static const Color background = Color(0xFFF7F7FB);
  /// Primary surfaces (cards/sheets).
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFF1F2F6);
  
  static const Color error = Color(0xFFEF5350); // Softer red (pastel)
  static const Color onError = Color(0xFFFFFFFF);
  
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color onBackground = Color(0xFF000000);
  static const Color onSurface = Color(0xFF000000);
  
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textDisabled = Color(0xFF9CA3AF);
  
  static const Color divider = Color(0xFFE6E8EF);
  static const Color border = Color(0xFFE6E8EF);
}

