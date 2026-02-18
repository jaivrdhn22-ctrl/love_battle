import '../enums/compatibility_tier.dart';

/// Helper class for compatibility tier classification and destiny triggers
/// 
/// This is a pure classification layer that does NOT modify:
/// - Core compatibility algorithm
/// - Scoring formulas
/// - Firestore structure
/// - Matching or chat logic
/// 
/// It only classifies existing compatibility scores into tiers.
class CompatibilityTierHelper {
  /// Get compatibility tier from score
  /// 
  /// Parameters:
  /// - [score]: Compatibility score (integer, typically 40-100)
  /// 
  /// Returns:
  /// - CompatibilityTier based on score ranges:
  ///   - 90+: soulmate
  ///   - 80-89: madeForYou
  ///   - 70-79: strongSpark
  ///   - <70: normal
  static CompatibilityTier getTier(int score) {
    if (score >= 90) return CompatibilityTier.soulmate;
    if (score >= 80) return CompatibilityTier.madeForYou;
    if (score >= 70) return CompatibilityTier.strongSpark;
    return CompatibilityTier.normal;
  }

  /// Check if destiny trigger should be activated
  /// 
  /// Returns true for:
  /// - soulmate (90+)
  /// - madeForYou (80-89)
  /// - strongSpark (70-79)
  /// 
  /// Returns false for:
  /// - normal (<70)
  /// 
  /// Parameters:
  /// - [tier]: CompatibilityTier to check
  /// 
  /// Returns:
  /// - true if destiny popup/game should be triggered
  static bool shouldTriggerDestiny(CompatibilityTier tier) {
    return tier == CompatibilityTier.soulmate ||
           tier == CompatibilityTier.madeForYou ||
           tier == CompatibilityTier.strongSpark;
  }

  /// Get destiny type string from tier
  /// 
  /// Used to determine which popup and game to open.
  /// 
  /// Parameters:
  /// - [tier]: CompatibilityTier to convert
  /// 
  /// Returns:
  /// - "soulmate" for soulmate tier
  /// - "made_for_you" for madeForYou tier
  /// - "strong_spark" for strongSpark tier
  /// - "none" for normal tier
  static String destinyTypeFromTier(CompatibilityTier tier) {
    switch (tier) {
      case CompatibilityTier.soulmate:
        return "soulmate";
      case CompatibilityTier.madeForYou:
        return "made_for_you";
      case CompatibilityTier.strongSpark:
        return "strong_spark";
      default:
        return "none";
    }
  }
}

