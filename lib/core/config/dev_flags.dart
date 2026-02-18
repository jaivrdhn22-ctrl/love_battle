/// Development flags for temporarily disabling features
/// 
/// To re-enable face verification, change disableFaceVerification to false
class DevFlags {
  /// When true, bypasses all face verification checks and treats all users as verified
  /// Does NOT delete any UI, services, or logic - only bypasses checks
  static const bool disableFaceVerification = true;
}

