import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/boost_completed_session.dart';

/// Local persistence for boost completion UX (survives process death / reinstall of session state).
///
/// Keys are scoped per Firebase UID.
class BoostSessionStorage {
  BoostSessionStorage._();
  static final BoostSessionStorage instance = BoostSessionStorage._();

  /// Persists [lastCompletedBoostSession] (JSON) and sets `boostCompletionPending: true`.
  static const String _kPendingSuffix = 'boostCompletionPending';
  static const String _kLastSessionSuffix = 'lastCompletedBoostSession';

  /// Mirrors persisted [boostCompletionPending] for lightweight UI wiring.
  final ValueNotifier<bool> completionPending = ValueNotifier<bool>(false);

  String? _uidKey(String suffix) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return null;
    return '${uid}_$suffix';
  }

  Future<void> hydrateFromDisk() async {
    final p = await isCompletionPending();
    completionPending.value = p;
  }

  Future<bool> isCompletionPending() async {
    final key = _uidKey(_kPendingSuffix);
    if (key == null) return false;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key) ?? false;
  }

  Future<BoostCompletedSession?> loadLastCompletedSession() async {
    final key = _uidKey(_kLastSessionSuffix);
    if (key == null) return null;
    final prefs = await SharedPreferences.getInstance();
    return BoostCompletedSession.fromJsonString(prefs.getString(key));
  }

  /// Persists [lastCompletedBoostSession] and sets `boostCompletionPending: true`.
  Future<void> saveCompletedSessionPending({
    required BoostCompletedSession session,
  }) async {
    final pendingKey = _uidKey(_kPendingSuffix);
    final sessionKey = _uidKey(_kLastSessionSuffix);
    if (pendingKey == null || sessionKey == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(sessionKey, session.toJsonString());
    await prefs.setBool(pendingKey, true);
    completionPending.value = true;
  }

  Future<void> clearCompletionPending() async {
  final pendingKey = _uidKey(_kPendingSuffix);
  if (pendingKey == null) return;

  final prefs = await SharedPreferences.getInstance();

  await prefs.setBool(pendingKey, false);

  // Remove stored completed session snapshot
  // so old boost popups never reappear.
  final sessionKey = _uidKey(_kLastSessionSuffix);

  if (sessionKey != null) {
    await prefs.remove(sessionKey);
  }

  completionPending.value = false;
}

  /// Clears in-memory notifier when user signs out (prefs remain per-UID).
  void resetNotifiers() {
    completionPending.value = false;
  }
}
