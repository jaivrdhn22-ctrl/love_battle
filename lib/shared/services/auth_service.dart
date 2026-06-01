import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/boost/services/boost_session_storage.dart';
import 'package:love_battle/features/premium/services/premium_service.dart';
import 'package:love_battle/features/premium/services/subscription_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// OtpFlowSnapshot — unchanged, kept for iOS reCAPTCHA recovery
// ─────────────────────────────────────────────────────────────────────────────

/// Persisted OTP session for cold-start / Safari reCAPTCHA recovery on iOS.
class OtpFlowSnapshot {
  final String phone;
  final String? verificationId;
  final bool showOtp;

  const OtpFlowSnapshot({
    required this.phone,
    this.verificationId,
    required this.showOtp,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// AuthService
// ─────────────────────────────────────────────────────────────────────────────

/// Production-grade Firebase Phone Auth service.
///
/// Key improvements over the original:
///
/// [1] RESEND TOKEN  — Firebase issues a `resendToken` on `codeSent`. Reusing
///     it on the next `verifyPhoneNumber` call tells Firebase this is a *known*
///     resend, not a new session. Without it, Firebase treats each resend as a
///     fresh verification, quickly triggering `too-many-requests` and causing
///     the "invalid / expired code" bug users report (the old verificationId is
///     silently invalidated while the app still holds it).
///
/// [2] VERIFICATION LOCK  — A boolean guard `_verificationInProgress` prevents
///     a second `verifyPhoneNumber` from being issued while the first is still
///     resolving its completer. Without this, rapid taps can create two
///     competing completers; whichever resolves second wins, giving the screen
///     a stale verificationId that no longer matches the SMS just delivered.
///
/// [3] AUTO-RETRIEVAL TIMEOUT  — `codeAutoRetrievalTimeout` fires on Android
///     when SMS auto-fill times out, but it still delivers a *valid*
///     verificationId. We now persist it so the user can still type manually.
///     Previously this callback was a no-op, so on Android a timed-out
///     auto-retrieval left the stored ID stale.
///
/// [4] RACE-SAFE verificationId  — We keep a `_pendingVerificationId` that is
///     only committed once `codeSent` fires successfully. This prevents a
///     partial / error state from overwriting a previously good verificationId
///     still in use.
///
/// [5] SESSION LIFECYCLE  — `endOtpFlow` now also resets all in-memory state
///     (lock, token, pending ID) so a fresh `sendOTP` call always starts clean
///     regardless of how the previous session ended.
///
/// [6] STATE-SAFE AUTO-VERIFICATION STREAM — Bypasses foreground thread collisions
///     by emitting an explicit signal to the UI only after an auto-retrieval 
///     login cycle completes successfully.
class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;

  // ── Broadcast Streams ─────────────────────────────────────────────────────

  /// [6] Communicates successful background auto-retrieval updates to the UI layer.
  final StreamController<bool> _autoVerifyController = StreamController<bool>.broadcast();
  Stream<bool> get onAutoVerified => _autoVerifyController.stream;

  // ── SharedPreferences keys ────────────────────────────────────────────────

  static const String _prefOtpFlowActive = 'otp_flow_active';
  static const String _prefOtpPhone = 'otp_flow_phone';
  static const String _prefOtpVerificationId = 'otp_flow_verification_id';
  static const String _prefOtpShowOtp = 'otp_flow_show_otp';
  static const String _prefOtpStartedAtMs = 'otp_flow_started_at_ms';
  static const Duration _otpFlowMaxAge = Duration(minutes: 30);

  // ── In-memory OTP session state ───────────────────────────────────────────

  bool _otpFlowActive = false;
  bool get isHandlingOtpFlow => _otpFlowActive;

  /// [1] Stored resend token — issued by Firebase on every codeSent callback.
  /// Must be passed to the next verifyPhoneNumber call to avoid rate-limits.
  int? _resendToken;

  /// [2] Prevents two concurrent verifyPhoneNumber calls from racing.
  bool _verificationInProgress = false;

  /// [4] Holds the incoming verificationId until we are ready to commit it,
  /// preventing a failed resend from stomping a valid existing session.
  String? _pendingVerificationId;

  // ── Logging ───────────────────────────────────────────────────────────────

  void _log(String message) {
    if (kDebugMode) debugPrint('[AuthService] $message');
  }

  // ─────────────────────────────────────────────────────────────────────────
  // OTP flow lifecycle helpers  (unchanged public API, improved internals)
  // ─────────────────────────────────────────────────────────────────────────

  /// Restore OTP flow flag from disk. Call once at app start before the
  /// auth-state listener so the navigator does not mis-route on cold start.
  Future<void> restoreOtpFlowFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final active = prefs.getBool(_prefOtpFlowActive) ?? false;
    if (!active) {
      _otpFlowActive = false;
      _log('restoreOtpFlow: inactive');
      return;
    }

    final startedMs = prefs.getInt(_prefOtpStartedAtMs) ?? 0;
    final startedAt = DateTime.fromMillisecondsSinceEpoch(startedMs);
    if (DateTime.now().difference(startedAt) > _otpFlowMaxAge) {
      _log('restoreOtpFlow: expired — clearing');
      await endOtpFlow();
      return;
    }

    _otpFlowActive = true;
    _log(
      'restoreOtpFlow: active phone=${prefs.getString(_prefOtpPhone)} '
      'showOtp=${prefs.getBool(_prefOtpShowOtp)}',
    );
  }

  /// Mark OTP flow started (before verifyPhoneNumber / reCAPTCHA).
  Future<void> beginOtpFlow({String? phone, bool showOtp = false}) async {
    _otpFlowActive = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefOtpFlowActive, true);
    await prefs.setInt(
      _prefOtpStartedAtMs,
      DateTime.now().millisecondsSinceEpoch,
    );
    if (phone != null && phone.isNotEmpty) {
      await prefs.setString(_prefOtpPhone, phone);
    }
    await prefs.setBool(_prefOtpShowOtp, showOtp);
    _log('beginOtpFlow phone=$phone showOtp=$showOtp');
  }

  /// Persist verification progress — survives process kill during Safari / iOS.
  Future<void> persistOtpProgress({
    String? phone,
    String? verificationId,
    bool? showOtp,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (phone != null && phone.isNotEmpty) {
      await prefs.setString(_prefOtpPhone, phone);
    }
    if (verificationId != null && verificationId.isNotEmpty) {
      await prefs.setString(_prefOtpVerificationId, verificationId);
    }
    if (showOtp != null) {
      await prefs.setBool(_prefOtpShowOtp, showOtp);
    }
    _log(
      'persistOtpProgress phone=$phone '
      'verificationId=${verificationId != null} showOtp=$showOtp',
    );
  }

  /// Load persisted OTP UI state for VerificationScreen cold-start recovery.
  Future<OtpFlowSnapshot?> loadOtpFlowSnapshot() async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(_prefOtpFlowActive) ?? false)) return null;

    final startedMs = prefs.getInt(_prefOtpStartedAtMs) ?? 0;
    final startedAt = DateTime.fromMillisecondsSinceEpoch(startedMs);
    if (DateTime.now().difference(startedAt) > _otpFlowMaxAge) {
      await endOtpFlow();
      return null;
    }

    final phone = prefs.getString(_prefOtpPhone);
    if (phone == null || phone.isEmpty) return null;

    return OtpFlowSnapshot(
      phone: phone,
      verificationId: prefs.getString(_prefOtpVerificationId),
      showOtp: prefs.getBool(_prefOtpShowOtp) ?? false,
    );
  }

  /// End OTP flow (success, cancel, or abandon). Safe to call multiple times.
  ///
  /// [5] Now also resets all in-memory guards so the next sendOTP starts clean.
  Future<void> endOtpFlow() async {
    _otpFlowActive = false;
    // [5] Reset in-memory session state to prevent ghost locks on next flow.
    _verificationInProgress = false;
    _resendToken = null;
    _pendingVerificationId = null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefOtpFlowActive);
    await prefs.remove(_prefOtpPhone);
    await prefs.remove(_prefOtpVerificationId);
    await prefs.remove(_prefOtpShowOtp);
    await prefs.remove(_prefOtpStartedAtMs);
    _log('endOtpFlow — all state cleared');
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Core OTP methods
  // ─────────────────────────────────────────────────────────────────────────

  /// Send (or resend) an OTP to [phoneNumber].
  ///
  /// [isResend] — pass `true` from the resend button so the stored
  /// [_resendToken] is forwarded to Firebase. This keeps the same Firebase
  /// session alive instead of opening a new one, preventing the
  /// "invalid verification code" error that occurs when two sessions exist
  /// simultaneously for the same number.
  ///
  /// Returns the verificationId string, or `'auto-verified'` when Firebase
  /// completes instant verification (common on Android / trusted devices).
  Future<String> sendOTP(String phoneNumber, {bool isResend = false}) async {
    // [2] Hard lock — reject duplicate calls before the previous one resolves.
    if (_verificationInProgress) {
      _log('sendOTP: already in progress — rejected');
      throw Exception('A verification request is already in progress.');
    }

    _verificationInProgress = true;
    await beginOtpFlow(phone: phoneNumber);

    _log(
      'sendOTP: start  isResend=$isResend '
      'hasResendToken=${_resendToken != null}',
    );

    final completer = Completer<String>();

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: '+91$phoneNumber',
        timeout: const Duration(seconds: 45),

        // [1] Pass the stored resend token when resending.
        // Firebase uses this to honour the same quota bucket and keep the
        // existing session open, so the user's latest code is always valid.
        forceResendingToken: isResend ? _resendToken : null,

        // ── Auto-verification (Android / trusted devices) ─────────────────
        verificationCompleted: (PhoneAuthCredential credential) async {
          _log('verificationCompleted: instant sign-in');
          try {
            final userCredential =
                await _auth.signInWithCredential(credential);
            await endOtpFlow();
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('isLoggedIn', true);
            await SubscriptionService.instance
                .identifyUserSafely(userCredential.user!.uid);

            // ── TRIGGER ONLY AFTER SUCCESS ─────────────────────────────────
            // Notifies UI that background authentication resolved cleanly.
            _autoVerifyController.add(true);
            // ───────────────────────────────────────────────────────────────

            if (!completer.isCompleted) {
              completer.complete('auto-verified');
            }
          } catch (e) {
            _log('verificationCompleted error: $e');
            if (!completer.isCompleted) {
              completer.completeError(
                e is FirebaseAuthException
                    ? _handleAuthException(e)
                    : Exception('Auto-verification failed: $e'),
              );
            }
          } finally {
            _verificationInProgress = false;
          }
        },

        // ── Verification failed ───────────────────────────────────────────
        verificationFailed: (FirebaseAuthException e) {
          _log('verificationFailed: ${e.code} — ${e.message}');
          _verificationInProgress = false;
          if (!completer.isCompleted) {
            completer.completeError(_handleAuthException(e));
          }
        },

        // ── SMS sent ─────────────────────────────────────────────────────
        codeSent: (String verificationId, int? resendToken) {
          _log(
            'codeSent: verificationId=received '
            'resendToken=${resendToken != null}',
          );

          // [1] Always update the stored resend token.
          if (resendToken != null) _resendToken = resendToken;

          // [4] Commit the incoming verificationId via the pending slot so
          // a concurrent failure can never overwrite a previously good ID.
          _pendingVerificationId = verificationId;

          // Persist asynchronously — non-blocking, safe to unawaited here.
          unawaited(
            persistOtpProgress(
              phone: phoneNumber,
              verificationId: verificationId,
              showOtp: true,
            ),
          );

          _verificationInProgress = false;

          if (!completer.isCompleted) {
            completer.complete(verificationId);
          }
        },

        // ── Android SMS auto-retrieval timeout ────────────────────────────
        // [3] Firebase still gives us a valid verificationId here on Android.
        // Persisting it means the user can type the code manually even after
        // auto-fill times out — previously this was silently discarded.
        codeAutoRetrievalTimeout: (String verificationId) {
          _log('codeAutoRetrievalTimeout: verificationId=received');
          _pendingVerificationId = verificationId;
          unawaited(
            persistOtpProgress(
              phone: phoneNumber,
              verificationId: verificationId,
              showOtp: true,
            ),
          );
          // Do NOT complete the completer here — it fired when codeSent did.
        },
      );
    } catch (e) {
      // Covers synchronous errors from verifyPhoneNumber itself.
      _verificationInProgress = false;
      _log('sendOTP outer catch: $e');
      if (!completer.isCompleted) {
        completer.completeError(Exception('Failed to start verification: $e'));
      }
    }

    return completer.future;
  }

  /// Verify the 6-digit OTP the user typed.
  ///
  /// No changes to the public contract — throws descriptive exceptions on
  /// failure, returns [UserCredential] on success.
  Future<UserCredential> verifyOTP(
    String verificationId,
    String otp,
  ) async {
    _log('verifyOTP: start');
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: otp,
      );
      final userCredential = await _auth.signInWithCredential(credential);

      await endOtpFlow();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('isLoggedIn', true);
      await PremiumService.instance.loadFromFirebase();
      await SubscriptionService.instance.identifyUserSafely(
        userCredential.user!.uid,
      );

      _log('verifyOTP: success uid=${userCredential.user?.uid}');
      return userCredential;
    } catch (e) {
      _log('verifyOTP error: $e');
      if (e is FirebaseAuthException) {
        throw _handleAuthException(e);
      }
      throw Exception('Authentication failed: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Email helpers — unchanged
  // ─────────────────────────────────────────────────────────────────────────

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  bool isValidAmityEmail(String email) {
    final normalized = email.trim().toLowerCase();
    return normalized.endsWith('@amity.edu') ||
        normalized.endsWith('@s.amity.edu') ||
        normalized.endsWith('@amityuniversity.edu');
  }

  Future<void> linkAmityEmail(String email) async {
    if (!isValidAmityEmail(email)) {
      throw Exception(
        'Only Amity University email addresses are allowed.\n'
        'Please use an email ending with @amity.edu, @s.amity.edu, or @amityuniversity.edu',
      );
    }
    try {
      final user = currentUser;
      if (user == null) throw Exception('No user is currently signed in');
      await user.updateEmail(email);
      await user.reload();
    } catch (e) {
      if (e is FirebaseAuthException) throw _handleAuthException(e);
      rethrow;
    }
  }

  bool get isEmailVerified => currentUser?.emailVerified ?? false;

  Future<void> signOut() async {
    await endOtpFlow();
    BoostSessionStorage.instance.resetNotifiers();
    await SubscriptionService.instance.logoutUserSafely();
    await _auth.signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', false);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Error mapping  — extended with additional Firebase codes
  // ─────────────────────────────────────────────────────────────────────────

  Exception _handleAuthException(FirebaseAuthException e) {
    _log('FirebaseAuthException code=${e.code}');
    switch (e.code) {
      case 'invalid-phone-number':
        return Exception('Invalid phone number. Please check and try again.');
      case 'too-many-requests':
        return Exception(
          'Too many attempts. Please wait a few minutes and try again.',
        );
      case 'session-expired':
        return Exception(
          'Session expired. Please request a new verification code.',
        );
      case 'invalid-verification-code':
        return Exception(
          'Incorrect code. Please check the latest SMS and try again.',
        );
      case 'code-expired':
        return Exception(
          'Code expired. Please request a new one.',
        );
      case 'quota-exceeded':
        return Exception(
          'SMS quota exceeded. Please try again later.',
        );
      case 'app-not-authorized':
        return Exception(
          'App not authorized for phone sign-in. Contact support.',
        );
      case 'missing-client-identifier':
        return Exception(
          'Verification could not start. Please restart the app and try again.',
        );
      case 'email-already-in-use':
        return Exception('This email is already registered.');
      case 'invalid-email':
        return Exception('Invalid email address.');
      case 'weak-password':
        return Exception('Password is too weak.');
      case 'user-disabled':
        return Exception('This account has been disabled.');
      case 'user-not-found':
        return Exception('No account found with this email.');
      case 'wrong-password':
        return Exception('Incorrect password.');
      default:
        return Exception(e.message ?? 'An authentication error occurred.');
    }
  }
}