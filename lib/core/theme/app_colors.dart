import 'package:flutter/material.dart';

class AppColors {
  static const LinearGradient primaryActionGradient = LinearGradient(
    colors: [Color(0xFFFF4D6D), Color(0xFF9B5CFF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const Color darkBaseBackground = Color(0xFF050507);
  static const Color darkChatTopBackground = Color(0xFF030308);

  static const LinearGradient darkBackgroundGradient = LinearGradient(
    colors: [
      Color(0xFF050507),
      Color(0xFF0A0B12),
      Color(0xFF111827),
      Color(0xFF1A1F3A),
      Color(0xFF2A2F6B),
    ],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient darkChatBackgroundGradient = LinearGradient(
    colors: [
      Color(0xFF030308),
      Color(0xFF0A0B12),
      Color(0xFF111827),
      Color(0xFF1A1F3A),
      Color(0xFF2A2F6B),
    ],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  const AppColors({
    required this.background,
    required this.surface,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
    required this.primary,
    required this.secondary,
    required this.primaryGradient,
    required this.accentGradient,
  });

  final Color background;
  final Color surface;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;
  final Color primary;
  final Color secondary;
  final LinearGradient primaryGradient;
  final LinearGradient accentGradient;
}

const AppColors lightColors = AppColors(
  background: Color(0xFFF7F7FB),
  surface: Colors.white,
  textPrimary: Color(0xFF111827),
  textSecondary: Color(0xFF6B7280),
  border: Color(0xFFE6E8EF),
  primary: Color(0xFFF48FB1),
  secondary: Color(0xFFCE93D8),
  primaryGradient: LinearGradient(
    colors: [Color(0xFFF48FB1), Color(0xFFCE93D8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  ),
  accentGradient: LinearGradient(
    colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF4C1D95)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  ),
);

const AppColors darkColors = AppColors(
  background: Color(0xFF0F0F14),
  surface: Color(0xFF1A1A22),
  textPrimary: Colors.white,
  textSecondary: Colors.white70,
  border: Colors.white10,
  primary: Color(0xFFFF4D6D),
  secondary: Color(0xFF9B5CFF),
  primaryGradient: LinearGradient(
    colors: [Color(0xFFFF4D6D), Color(0xFF9B5CFF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  ),
  accentGradient: LinearGradient(
    colors: [Color(0xFF6A1B9A), Color(0xFF1E88E5)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  ),
);
