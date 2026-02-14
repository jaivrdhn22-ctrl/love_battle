import 'package:cloud_firestore/cloud_firestore.dart';
import 'soulmate_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';

/// Service for managing soulmate curiosity system
/// Detects high compatibility soulmates and manages curiosity banner display
class SoulmateCuriosityService {
  static final SoulmateCuriosityService _instance = SoulmateCuriosityService._internal();
  factory SoulmateCuriosityService() => _instance;
  SoulmateCuriosityService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();

  // Session tracking (in-memory only, resets on app restart)
  DateTime? _sessionStartTime;
  int _swipeCount = 0;
  bool _bannerDismissed = false;
  bool? _cachedSoulmateExists;

  /// Minimum compatibility threshold for soulmate detection
  static const int _soulmateThreshold = 80;

  /// Minimum swipes required to show curiosity
  static const int _minSwipes = 15;

  /// Minimum session time in minutes
  static const int _minSessionMinutes = 10;

  /// Initialize session tracking
  void startSession() {
    _sessionStartTime = DateTime.now();
    _swipeCount = 0;
    _bannerDismissed = false;
    _cachedSoulmateExists = null; // Reset cache on new session
  }

  /// Record a swipe action (like or pass)
  void recordSwipe() {
    _swipeCount++;
  }

  /// Mark banner as dismissed for this session and persist to Firestore
  Future<void> dismissBanner() async {
    _bannerDismissed = true;
    
    // Also mark as shown in Firestore to start 24-hour cooldown
    final currentUid = _authService.currentUser?.uid;
    if (currentUid != null) {
      await markBannerAsShown(currentUid);
    }
  }

  /// Check if a high compatibility soulmate (>=80%) exists
  /// Returns false on any error to ensure fail-safe behavior
  Future<bool> hasHighCompatibilitySoulmate(String uid) async {
    try {
      // Use cached result if available
      if (_cachedSoulmateExists != null) {
        return _cachedSoulmateExists!;
      }

      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null || currentUid != uid) {
        return false;
      }

      // Get current user data to determine opposite gender
      final currentUserData = await _userService.getCurrentUserData();
      if (currentUserData == null) {
        return false;
      }

      final currentGender = currentUserData['gender']?.toString().toLowerCase() ?? '';
      if (currentGender.isEmpty) {
        return false;
      }

      // Determine opposite gender
      final oppositeGender = currentGender == 'female' ? 'male' : 'female';

      // Phase-2: Fetch verified profiles of opposite gender
      // Limit to reasonable number to avoid heavy computation (optimized for scale)
      final querySnapshot = await _firestore
          .collection('users')
          .where('gender', isEqualTo: oppositeGender)
          .where('amityVerified', isEqualTo: true)
          .limit(100) // Phase-2: Increased to 100 for better detection (still efficient)
          .get();

      if (querySnapshot.docs.isEmpty) {
        _cachedSoulmateExists = false;
        return false;
      }

      // Phase-2: Check compatibility for each profile
      // Use parallel processing but limit concurrent operations for performance
      final compatibilityChecks = <Future<int>>[];
      final profileIds = <String>[];

      for (var doc in querySnapshot.docs) {
        if (doc.id == currentUid) continue;
        
        final profileId = doc.id;
        profileIds.add(profileId);
        
        // Calculate compatibility with timeout to prevent hanging
        compatibilityChecks.add(
          SoulmateService.getCompatibility(currentUid, profileId)
              .timeout(const Duration(seconds: 5), onTimeout: () => 0)
              .catchError((e) => 0), // Return 0 on error
        );
      }

      if (compatibilityChecks.isEmpty) {
        _cachedSoulmateExists = false;
        return false;
      }

      // Wait for all compatibility checks
      final results = await Future.wait(compatibilityChecks);

      // Check if any profile has >= 80% compatibility
      for (var compatibility in results) {
        if (compatibility >= _soulmateThreshold) {
          _cachedSoulmateExists = true;
          return true;
        }
      }

      _cachedSoulmateExists = false;
      return false;
    } catch (e) {
      // Fail-safe: return false on any error
      _cachedSoulmateExists = false;
      return false;
    }
  }

  /// Determine if curiosity banner should be shown
  /// Returns true only if:
  /// - User has swiped >= 15 profiles OR session >= 10 minutes
  /// - High compatibility soulmate exists (>=80%)
  /// - Banner hasn't been dismissed this session
  /// - 24 hours have passed since last banner was shown
  Future<bool> shouldShowCuriosityBanner(String uid) async {
    try {
      // Don't show if already dismissed this session
      if (_bannerDismissed) {
        return false;
      }

      // Check 24-hour cooldown from Firestore
      final isOnCooldown = await _isBannerOnCooldown(uid);
      if (isOnCooldown) {
        return false;
      }

      // Check if soulmate exists first (fail-fast)
      final soulmateExists = await hasHighCompatibilitySoulmate(uid);
      if (!soulmateExists) {
        return false;
      }

      // Check engagement requirements
      final hasEnoughSwipes = _swipeCount >= _minSwipes;
      
      final hasEnoughSessionTime = _sessionStartTime != null &&
          DateTime.now().difference(_sessionStartTime!).inMinutes >= _minSessionMinutes;

      // Show if either condition is met
      return hasEnoughSwipes || hasEnoughSessionTime;
    } catch (e) {
      // Fail-safe: don't show banner on error
      return false;
    }
  }

  /// Check if banner is on 24-hour cooldown
  /// Returns true if banner was shown within last 24 hours
  Future<bool> _isBannerOnCooldown(String uid) async {
    try {
      final userDoc = _firestore.collection('users').doc(uid);
      final userData = await userDoc.get();
      
      if (!userData.exists) {
        return false; // No cooldown if user doc doesn't exist
      }

      final data = userData.data();
      final lastBannerShown = data?['lastCuriosityBannerShownAt'];
      
      if (lastBannerShown == null) {
        return false; // No cooldown if never shown
      }

      // Handle both Timestamp and DateTime
      DateTime? lastShownTime;
      if (lastBannerShown is Timestamp) {
        lastShownTime = lastBannerShown.toDate();
      } else if (lastBannerShown is DateTime) {
        lastShownTime = lastBannerShown;
      }

      if (lastShownTime == null) {
        return false; // Invalid data, allow showing
      }

      // Check if 24 hours have passed
      final hoursSinceLastShown = DateTime.now().difference(lastShownTime).inHours;
      return hoursSinceLastShown < 24;
    } catch (e) {
      // Fail-safe: on error, allow showing (don't block user experience)
      return false;
    }
  }

  /// Mark banner as shown and save timestamp to Firestore
  /// This persists the 24-hour cooldown across app sessions
  Future<void> markBannerAsShown(String uid) async {
    try {
      final userDoc = _firestore.collection('users').doc(uid);
      await userDoc.set({
        'lastCuriosityBannerShownAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      // Fail-safe: silently ignore errors to prevent crashes
      // Cooldown will reset on next app session, but that's acceptable
    }
  }

  /// Get current swipe count (for debugging/testing)
  int get swipeCount => _swipeCount;

  /// Get session duration in minutes
  int get sessionDurationMinutes {
    if (_sessionStartTime == null) return 0;
    return DateTime.now().difference(_sessionStartTime!).inMinutes;
  }

  /// Reset session (useful for testing)
  void resetSession() {
    startSession();
  }
}

