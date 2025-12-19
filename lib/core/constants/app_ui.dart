import 'package:flutter/material.dart';

/// UI primitives used across Amor Phase‑1 for consistent spacing,
/// radii, animation timings and shadows.
class AppUI {
  AppUI._();

  // Spacing
  static const double xs = 6;
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;

  // Radii
  static const double r12 = 12;
  static const double r16 = 16;
  static const double r20 = 20;
  static const double r24 = 24;
  static const double r28 = 28;

  // Motion
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration med = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 320);
  static const Curve curve = Curves.easeOutCubic;

  // Reduced shadow opacity by ~50%
  static List<BoxShadow> softShadow(Color color) => <BoxShadow>[
        BoxShadow(
          color: color.withValues(alpha: 6.5), // Reduced from 13
          blurRadius: 22,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: color.withValues(alpha: 5), // Reduced from 10
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ];
}


