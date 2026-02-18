/// Destiny Controller
/// 
/// Controls when the destiny popup appears (rare, not spam).
/// 
/// Rules:
/// - Show only if compatibility tier >= strongSpark
/// - Max once every 24 hours
/// - Store last shown time locally
/// - Simple safe version (no Firestore)
class DestinyController {
  DestinyController._();

  static DateTime? _lastShown;

  /// Check if destiny popup can be shown
  /// 
  /// Returns true if:
  /// - Never shown before, OR
  /// - Last shown was 24+ hours ago
  /// 
  /// Returns false if:
  /// - Shown within last 24 hours
  static bool canShowDestiny() {
    if (_lastShown == null) return true;
    final diff = DateTime.now().difference(_lastShown!);
    return diff.inHours >= 24;
  }

  /// Mark destiny popup as shown
  /// 
  /// Records current timestamp to prevent showing again for 24 hours
  static void markShown() {
    _lastShown = DateTime.now();
  }

  /// Reset the controller (for testing/debugging)
  static void reset() {
    _lastShown = null;
  }
}

