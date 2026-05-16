import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/boost/services/boost_session_storage.dart';
import 'package:love_battle/features/premium/services/premium_service.dart';
import 'package:love_battle/features/premium/services/subscription_service.dart';
/// Service for handling Firebase Authentication
/// 
/// Handles:
/// - Phone OTP verification
/// - Amity email domain validation
/// - User authentication state
class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// 🔹 ADDED: Flag to track if we're in the middle of OTP flow
  /// This prevents iOS from jumping back to initial screen when Firebase
  /// auth state refreshes during OTP verification
  bool isHandlingOtpFlow = false;

  /// Get current authenticated user
  User? get currentUser => _auth.currentUser;

  /// Stream of auth state changes
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Send OTP to phone number
  /// Returns verification ID for OTP verification
  Future<String> sendOTP(String phoneNumber) async {
    final completer = Completer<String>();
    
    await _auth.verifyPhoneNumber(
      phoneNumber: '+91$phoneNumber',
      timeout: const Duration(seconds: 60),
      verificationCompleted: (PhoneAuthCredential credential) async {
        try {
          await _auth.signInWithCredential(credential);
          if (!completer.isCompleted) {
            completer.complete('auto-verified');
          }
        } catch (e) {
          if (!completer.isCompleted) {
            if (e is FirebaseAuthException) {
              completer.completeError(_handleAuthException(e));
            } else {
              completer.completeError(Exception('Authentication failed: ${e.toString()}'));
            }
          }
        }
      },
      verificationFailed: (FirebaseAuthException e) {
        if (!completer.isCompleted) {
          completer.completeError(_handleAuthException(e));
        }
      },
      codeSent: (String verificationId, int? resendToken) {
        if (!completer.isCompleted) {
          completer.complete(verificationId);
        }
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        // Timeout - verification ID still valid, but don't complete here
      },
    );

    return completer.future;
  }

  /// Verify OTP code
  Future<UserCredential> verifyOTP(String verificationId, String otp) async {
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: otp,
      );
      final userCredential = await _auth.signInWithCredential(credential);

      // 🔥 STEP 2: save login state locally
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('isLoggedIn', true);
      await PremiumService.instance.loadFromFirebase();
      await SubscriptionService.instance.identifyUserSafely(
        userCredential.user!.uid,
      );

    // 🔥 STEP 3: return result
    return userCredential;
    } catch (e) {
      if (e is FirebaseAuthException) {
        throw _handleAuthException(e);
      } else {
        throw Exception('Authentication failed: ${e.toString()}');
      }
    }
  }

  /// Verify Amity email domain
  /// Only allows @amity.edu and @amityuniversity.edu
  bool isValidAmityEmail(String email) {
    final normalized = email.trim().toLowerCase();
    return normalized.endsWith('@amity.edu') || 
           normalized.endsWith('@amityuniversity.edu');
  }

  /// Link email to current user account
  /// Validates Amity domain before linking
  Future<void> linkAmityEmail(String email) async {
    if (!isValidAmityEmail(email)) {
      throw Exception(
        'Only Amity University email addresses are allowed.\n'
        'Please use an email ending with @amity.edu or @amityuniversity.edu'
      );
    }

    try {
      final user = currentUser;
      if (user == null) {
        throw Exception('No user is currently signed in');
      }

      // Create email credential and link it
      // Note: For Phase-1, we'll just update the email and mark as verified
      // In production, you'd want proper email verification flow
      await user.updateEmail(email);
      
      // For Phase-1, we'll mark as verified immediately
      // In production, wait for email verification link
      await user.reload();
    } catch (e) {
      if (e is FirebaseAuthException) {
        throw _handleAuthException(e);
      }
      rethrow;
    }
  }

  /// Check if current user's email is verified
  bool get isEmailVerified {
    final user = currentUser;
    return user?.emailVerified ?? false;
  }

  /// Sign out current user
  Future<void> signOut() async {
    BoostSessionStorage.instance.resetNotifiers();
    await SubscriptionService.instance.logoutUserSafely();
    await _auth.signOut();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', false);
  }

  /// Handle Firebase auth exceptions with user-friendly messages
  Exception _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-phone-number':
        return Exception('Invalid phone number. Please check and try again.');
      case 'too-many-requests':
        return Exception('Too many attempts. Please try again later.');
      case 'session-expired':
        return Exception('Session expired. Please request a new code.');
      case 'invalid-verification-code':
        return Exception('Invalid verification code. Please try again.');
      case 'code-expired':
        return Exception('Verification code expired. Please request a new one.');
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