import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'theme_extensions.dart';

/// Premium UI Kit Theme
/// Color distribution: Rose Pink 60%, Lavender 40%, Grey tones for body/metadata
/// Typography: Serif luxury font (Playfair Display/Cormorant) for brand headings
/// Body font: Inter or Poppins
class AppThemeKit {
  AppThemeKit._();

  // ========== COLORS ==========
  
  // Rose Pink (60% usage) - Brand headlines, primary CTA, match popup
  static const Color rosePink = Color(0xFFF48FB1);
  static const Color rosePinkDark = Color(0xFFE91E63);
  static const Color rosePinkLight = Color(0xFFFCE4EC);
  
  // Lavender (40% usage) - Heart/Like button, Game Available banner, Questionnaire intro, ecosystem loading
  static const Color lavender = Color(0xFFCE93D8);
  static const Color lavenderDark = Color(0xFFBA68C8);
  static const Color lavenderLight = Color(0xFFF3E5F5);
  
  // Grey tones - Body text and metadata
  static const Color background = Color(0xFFF7F7FB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFF1F2F6);
  
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textDisabled = Color(0xFF9CA3AF);
  
  static const Color border = Color(0xFFE6E8EF);
  static const Color divider = Color(0xFFE6E8EF);
  
  static const Color error = Color(0xFFEF5350);
  static const Color onError = Color(0xFFFFFFFF);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onSecondary = Color(0xFFFFFFFF);

  // ========== TYPOGRAPHY ==========
  
  // Serif luxury font for brand headings: Playfair Display / Cormorant
  // Body font: Inter or Poppins
  // Weights hierarchy:
  //   Name / main title  -> 600
  //   Subtitle / year    -> 300
  //   Body paragraphs    -> 400
  //   Captions           -> 300
  // Letter spacing +0.5 on headings, +0.2 on body
  
  // Headlines (Serif luxury font - Playfair Display, weight 600, letter spacing +0.5)
  static TextStyle headlineLarge(BuildContext context) =>
      GoogleFonts.playfairDisplay(
        fontSize: 30,
        fontWeight: FontWeight.w600,
        height: 1.15,
        letterSpacing: 0.5,
        color: context.colors.textPrimary,
      );
  
  static TextStyle headlineMedium(BuildContext context) =>
      GoogleFonts.playfairDisplay(
        fontSize: 26,
        fontWeight: FontWeight.w600,
        height: 1.18,
        letterSpacing: 0.5,
        color: context.colors.textPrimary,
      );
  
  static TextStyle headlineSmall(BuildContext context) =>
      GoogleFonts.playfairDisplay(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: 0.5,
        color: context.colors.textPrimary,
      );
  
  // Body text (Inter, weight 400, letter spacing +0.2)
  static TextStyle bodyLarge(BuildContext context) => GoogleFonts.inter(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.35,
    letterSpacing: 0.2,
    color: context.colors.textPrimary,
  );
  
  static TextStyle bodyMedium(BuildContext context) => GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.35,
    letterSpacing: 0.2,
    color: context.colors.textPrimary,
  );
  
  static TextStyle bodySmall(BuildContext context) => GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.3,
    letterSpacing: 0.2,
    color: context.colors.textSecondary,
  );
  
  // Labels (for form fields, weight 400)
  static TextStyle labelMedium(BuildContext context) => GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.25,
    letterSpacing: 0.2,
    color: context.colors.textPrimary,
  );
  
  // Error text (weight 300)
  static TextStyle errorText(BuildContext context) => GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w300,
    height: 1.3,
    letterSpacing: 0.2,
    color: Theme.of(context).colorScheme.error,
  );
  
  // Placeholder text (weight 300)
  static TextStyle placeholderText(BuildContext context) => GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w300,
    height: 1.35,
    letterSpacing: 0.2,
    color: context.colors.textSecondary,
  );
  
  // Subtitle / Year (weight 300, letter spacing +0.2)
  static TextStyle subtitle(BuildContext context) => GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w300,
    height: 1.3,
    letterSpacing: 0.2,
    color: context.colors.textSecondary,
  );
  
  // Caption (weight 300, letter spacing +0.2)
  static TextStyle caption(BuildContext context) => GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w300,
    height: 1.3,
    letterSpacing: 0.2,
    color: context.colors.textSecondary,
  );

  // ========== SPACING ==========
  
  static const double spacingXS = 6;
  static const double spacingSM = 10;
  static const double spacingMD = 16;
  static const double spacingLG = 24;
  static const double spacingXL = 32;
  
  // ========== BORDER RADIUS ==========
  
  static const double radius16 = 16; // Form fields
  static const double radius20 = 20; // Cards
  static const double radiusPill = 999; // Pill buttons

  // ========== BORDERS ==========
  
  static const double borderWidth = 1.2; // Form fields

  // ========== ELEVATION ==========
  
  static const double elevationThin = 2; // Thin elevation for CTA buttons
}

