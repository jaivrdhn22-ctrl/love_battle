import 'package:flutter/material.dart';

/// Dark-mode-only cinematic glass tokens for the profile hub cards.
abstract final class ProfileDarkGlass {
  static bool isActive(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static const Color surfaceDeep = Color(0xFF1E1630);
  static const Color surfaceMid = Color(0xFF251B3D);
  static const Color surfaceLift = Color(0xFF2B1745);

  static const Color accentLavender = Color(0xFFC4A8FF);
  static const Color accentPink = Color(0xFFE8A4D4);
  static const Color accentViolet = Color(0xFFAA88EE);

  static Color primaryText([double opacity = 0.92]) =>
      Colors.white.withValues(alpha: opacity);

  static Color secondaryText([double opacity = 0.65]) =>
      Colors.white.withValues(alpha: opacity);

  static Color glassBorder([double opacity = 0.08]) =>
      Colors.white.withValues(alpha: opacity);

  static List<BoxShadow> cardShadows({double purpleGlow = 0.12}) => [
        BoxShadow(
          color: Colors.purple.withValues(alpha: purpleGlow),
          blurRadius: 30,
          spreadRadius: 2,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.4),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ];

  static BoxDecoration shell({
    required BorderRadius borderRadius,
    List<Color>? gradientColors,
    double purpleGlow = 0.12,
  }) =>
      BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors ??
              const [surfaceMid, surfaceDeep, surfaceLift],
          stops: gradientColors != null ? null : const [0.0, 0.55, 1.0],
        ),
        border: Border.all(color: glassBorder()),
        boxShadow: cardShadows(purpleGlow: purpleGlow),
      );
}
