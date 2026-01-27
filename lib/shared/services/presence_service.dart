import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

class PresenceService with WidgetsBindingObserver {
  static final PresenceService _instance = PresenceService._internal();
  factory PresenceService() => _instance;
  PresenceService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isInitialized = false;

  void initialize() {
    if (_isInitialized) return;
    WidgetsBinding.instance.addObserver(this);
    _isInitialized = true;
    _updatePresence(true);
  }

  void dispose() {
    if (!_isInitialized) return;
    WidgetsBinding.instance.removeObserver(this);
    _updatePresence(false);
    _isInitialized = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    switch (state) {
      case AppLifecycleState.resumed:
        _updatePresence(true);
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        _updatePresence(false);
        break;
      case AppLifecycleState.hidden:
        _updatePresence(false);
        break;
    }
  }

  void _updatePresence(bool isOnline) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      _firestore.collection('presence').doc(uid).set({
        'isOnline': isOnline,
        'lastActive': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      // Silently handle errors
    }
  }

  /// DEBUG: Create presence document for current user
  /// Fire-and-forget method for debugging purposes
  void debugCreatePresence() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    _firestore.collection('presence').doc(uid).set({
      'isOnline': true,
      'showOnlineStatus': true,
      'lastActiveAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)).catchError((_) {
      // Silently handle errors
    });
  }

  /// Update showOnlineStatus field in Firestore presence document
  /// Fire-and-forget method that fails silently if user is not authenticated
  void updateShowOnlineStatus(bool value) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      _firestore.collection('presence').doc(uid).set({
        'showOnlineStatus': value,
      }, SetOptions(merge: true)).catchError((_) {
        // Silently handle errors
      });
    } catch (e) {
      // Silently handle errors
    }
  }

  /// Pure helper method to get presence label based on visibility settings and status
  /// Returns "online", "recent", or null based on the provided parameters
  String? getPresenceLabel({
    required bool currentUserShowOnlineStatus,
    required bool otherUserShowOnlineStatus,
    required bool isOnline,
    required Timestamp? lastActiveAt,
  }) {
    // Rule 1: If current user doesn't show online status, return null
    if (!currentUserShowOnlineStatus) {
      return null;
    }

    // Rule 2: If other user doesn't show online status, return null
    if (!otherUserShowOnlineStatus) {
      return null;
    }

    // Rule 3: If user is online, return "online"
    if (isOnline) {
      return "online";
    }

    // Rule 4: If user is offline but was active within last 24 hours, return "recent"
    if (lastActiveAt != null) {
      final lastActiveDateTime = lastActiveAt.toDate();
      final now = DateTime.now();
      final difference = now.difference(lastActiveDateTime);
      
      if (difference.inHours < 24) {
        return "recent";
      }
    }

    // Rule 5: Otherwise return null
    return null;
  }
}

