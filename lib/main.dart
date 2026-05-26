import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide User;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/constants/app_routes.dart';
import 'core/config/dev_flags.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'core/ui/global_background.dart';
import 'screens/boot_shell_screen.dart';
import 'features/boost/widgets/boost_completion_coordinator.dart';
import 'features/premium/services/premium_service.dart';
import 'features/premium/services/subscription_service.dart';
import 'shared/services/auth_service.dart';
import 'shared/services/presence_service.dart';
import 'shared/services/chat_service.dart';
import 'shared/services/user_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Prevent duplicate Firebase crash
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    if (kDebugMode) debugPrint("Firebase init error: $e");
  }

  // RevenueCat (anonymous until Firebase auth resolves)
  await SubscriptionService.instance.initializeSafely();

  // Supabase
  await Supabase.initialize(
    url: 'https://lxhagvduohgcmgtdoyoh.supabase.co',
    anonKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imx4aGFndmR1b2hnY21ndGRveW9oIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjY3Mzg0NTgsImV4cCI6MjA4MjMxNDQ1OH0.oz0CushLv_gsGq_rWHADGl49j1k9mErYlCMQoF0N3z4',
  );

  final themeController = ThemeController();

  runApp(
    ChangeNotifierProvider<ThemeController>.value(
      value: themeController,
      child: const AmorApp(),
    ),
  );
}

class AmorApp extends StatefulWidget {
  const AmorApp({super.key});

  @override
  State<AmorApp> createState() => _AmorAppState();
}

class _AmorAppState extends State<AmorApp> {
  final AuthService _authService = AuthService();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription? _authStateSubscription;
  String? _initialRoute;
  Object? _routeArguments;
  bool _isDeterminingRoute = true;
  bool _hasHandledInitialNavigation = false;
  bool _hasHandledLogoutRedirect = false;
  Timer? _pendingLogoutNavigation;

  void _logAuth(String message) {
    if (kDebugMode) debugPrint('[Auth] $message');
  }

  @override
  void initState() {
    super.initState();

    // 🔧 ONE-TIME CHAT MIGRATION
    // Runs only once per install using a SharedPreferences flag
    Future.microtask(() => _runMigrationIfNeeded());

    // Restore OTP flow before auth listener / routing (iOS Safari recovery).
    unawaited(_bootstrapAuth());

    // ✅ PRODUCTION-SAFE AUTH LISTENER — attached after OTP restore in _bootstrapAuth.
  }

  Future<void> _bootstrapAuth() async {
    await _authService.restoreOtpFlowFromPrefs();
    _logAuth(
      'bootstrap: isHandlingOtpFlow=${_authService.isHandlingOtpFlow} '
      'currentUser=${FirebaseAuth.instance.currentUser?.uid}',
    );

    _authStateSubscription?.cancel();
    _authStateSubscription = _authService.authStateChanges.listen(_onAuthStateChanged);

    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _determineInitialRoute();
      });
    }
  }

  void _onAuthStateChanged(User? user) {
    _logAuth(
      'authStateChanges: user=${user?.uid} '
      'isHandlingOtpFlow=${_authService.isHandlingOtpFlow} '
      'isDeterminingRoute=$_isDeterminingRoute',
    );

    // 🚫 During cold-start determination, _determineInitialRoute() owns routing.
    if (_isDeterminingRoute) return;

    // 🚫 iOS Phone Auth: reCAPTCHA / verifyPhoneNumber can emit transient null.
    if (_authService.isHandlingOtpFlow) {
      _pendingLogoutNavigation?.cancel();
      _pendingLogoutNavigation = null;
      return;
    }

    if (user == null) {
      _scheduleLogoutNavigationIfStillSignedOut();
    } else {
      // ── LOGIN / SESSION RESTORE ──────────────────────────────────────────
      _pendingLogoutNavigation?.cancel();
      _pendingLogoutNavigation = null;
      _hasHandledLogoutRedirect = false;
      PresenceService().initialize();

      Future.microtask(() async {
        try {
          await PremiumService.instance.loadFromFirebase();
        } catch (e) {
          debugPrint("Premium sync error (auth): $e");
        }
        await SubscriptionService.instance.identifyUserSafely(user.uid);
      });

      // 🚀 LATE RESOLVE SAFETY NET
      if (_initialRoute == AppRoutes.welcome &&
          !_hasHandledInitialNavigation) {
            if (_authService.isHandlingOtpFlow) {
              _pendingLogoutNavigation?.cancel();
              _pendingLogoutNavigation = null;

              _logAuth(
                'Late resolve skipped — OTP flow active',
              );

              return;
            }

            _logAuth('Late resolve — re-routing from /welcome');

            if (mounted) {
              setState(() {
                _isDeterminingRoute = true;
                _hasHandledInitialNavigation = false;
              });
            }

            _determineInitialRoute();
          }
    }
  }

  /// Debounce null auth during iOS reCAPTCHA handoff (transient null).
  void _scheduleLogoutNavigationIfStillSignedOut() {
    if (_hasHandledLogoutRedirect) return;

    _pendingLogoutNavigation?.cancel();
    _pendingLogoutNavigation = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      if (_authService.isHandlingOtpFlow) {
        _logAuth('logout debounce: skipped — OTP flow active');
        return;
      }
      if (FirebaseAuth.instance.currentUser != null) {
        _logAuth('logout debounce: skipped — user restored');
        return;
      }
      if (_hasHandledLogoutRedirect) return;

      _logAuth('logout debounce: navigating to /welcome');
      _hasHandledLogoutRedirect = true;
      PresenceService().dispose();
      unawaited(SubscriptionService.instance.logoutUserSafely());
      _navigatorKey.currentState?.pushNamedAndRemoveUntil(
        AppRoutes.welcome,
        (_) => false,
      );
    });
  }

  // Only runs migration once per install
  Future<void> _runMigrationIfNeeded() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final alreadyMigrated = prefs.getBool('chat_migration_done') ?? false;
      if (!alreadyMigrated) {
        await ChatService().migrateOldChats();
        await prefs.setBool('chat_migration_done', true);
      }
    } catch (e) {
      if (kDebugMode) debugPrint("Migration error: $e");
    }
  }

  /// Determine initial route based on auth state and onboarding step.
  ///
  /// PRIMARY FIX: Uses authStateChanges().first instead of .currentUser.
  /// On real devices, Firebase restores the persisted session asynchronously
  /// from device Keystore/Keychain (300–800ms). .currentUser returns null
  /// if called before that completes. authStateChanges().first awaits it.
  Future<void> _determineInitialRoute() async {
    await _authService.restoreOtpFlowFromPrefs();

    final prefs = await SharedPreferences.getInstance();
    final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;

    // ⚡ OTP recovery: resume verification after Safari / process restart.
    if (_authService.isHandlingOtpFlow) {
      _logAuth('initialRoute: OTP flow active → /verification');
      _initialRoute = AppRoutes.verification;
      _isDeterminingRoute = false;
      if (mounted) setState(() {});
      return;
    }

    // ⚡ FAST PATH
    if (!isLoggedIn) {
      _initialRoute = AppRoutes.welcome;
      _isDeterminingRoute = false;
      if (mounted) setState(() {});
      return;
    }

    // 🔒 Firebase check
    User? user = await FirebaseAuth.instance.authStateChanges().first;

    if (user == null) {
      await prefs.setBool('isLoggedIn', false);
      _initialRoute = AppRoutes.welcome;
      _isDeterminingRoute = false;
      if (mounted) setState(() {});
      return;
    }

    await PremiumService.instance.loadFromFirebase();
    await SubscriptionService.instance.identifyUserSafely(user.uid);

    // ✅ User confirmed logged in — safe to initialize presence now
    PresenceService().initialize();

    final userService = UserService();
    final userData = await userService.getCurrentUserData();

    if (userData == null) {
      // Fail-safe: authenticated but Firestore data not yet available
      _initialRoute = AppRoutes.home;
    } else {
      final gender = userData['gender'] ?? 'female';
      final faceVerified = userData['faceVerified'] == true;
      final qCompleted = userData['q_completed'] == true ||
          userData['onboardingStep'] == 'music' ||
          userData['onboardingStep'] == 'completed';
      final onboardingCompleted = userData['onboardingStep'] == 'completed';

      // Check profile photo — both photoUrls list and profilePhotoUrl field
      final photos = (userData['photos'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList();

      final profilePhotoUrl = userData['profilePhotoUrl']?.toString();

      final hasProfilePhoto = (photos != null && photos.isNotEmpty) ||
          (profilePhotoUrl != null && profilePhotoUrl.isNotEmpty);

      
      // 🚫 Face verification temporarily disabled
      // final shouldRequireFaceVerification = false;

      if (onboardingCompleted || userData['q_completed'] == true) {
        _initialRoute = AppRoutes.home;
        _routeArguments = gender;
      } else if (false) {
        _initialRoute = AppRoutes.faceVerification;
      }
      // 🚨 ROUTE ONLY USING onboardingStep
      else if (userData['onboardingStep'] == 'interests') {
        _initialRoute = AppRoutes.interests;
      } else if (userData['onboardingStep'] == 'questions') {
        _initialRoute = AppRoutes.soulmateQuestions;
      } else {
        _initialRoute = AppRoutes.home;
        _routeArguments = gender;

        // 💎 SAFE SOULMATE COUNT — non-blocking, runs after full onboarding
        Future.microtask(() async {
          try {
            await UserService().updateSoulmateLinkedCount();
          } catch (e) {
            if (kDebugMode) debugPrint("Soulmate count error: $e");
          }
        });
      }
    }

    _isDeterminingRoute = false;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _pendingLogoutNavigation?.cancel();
    PresenceService().dispose();
    _authStateSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ThemeController>();

    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Amor',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: controller.themeMode,
      home: BootShellScreen(),
      onGenerateRoute: AppRoutes.onGenerateRoute,
      builder: (context, child) {
        return BoostCompletionCoordinator(
          navigatorKey: _navigatorKey,
          child: GlobalBackground(
            child: AppStartGate(
              navigatorKey: _navigatorKey,
              isDetermining: _isDeterminingRoute,
              resolvedRoute: _initialRoute,
              routeArguments: _routeArguments,
              hasNavigated: _hasHandledInitialNavigation,
              onNavigated: () {
                if (mounted) {
                  setState(() {
                     _hasHandledInitialNavigation = true;
                    _isDeterminingRoute = false;
                  });
                }
              },
              child: child!,
            ),
          ),
        );
      },
    );
  }
}

/// 🔒 ROCK-SOLID GATE WIDGET WITH ONE-TIME NAVIGATION GUARD
///
/// Prevents any route from building before the auth decision is made.
/// Ensures navigation happens exactly once per determination cycle.
/// Invisibly handles navigation while BootShellScreen is displayed.
///
/// RE-ARM SUPPORT: When the late-resolve safety net in initState resets
/// _hasHandledInitialNavigation → false, didUpdateWidget detects the change
/// and clears _hasScheduledNavigation so the gate can fire a second time
/// with the corrected route.
class AppStartGate extends StatefulWidget {
  final GlobalKey<NavigatorState> navigatorKey;
  final bool isDetermining;
  final String? resolvedRoute;
  final Object? routeArguments;
  final bool hasNavigated;
  final VoidCallback onNavigated;
  final Widget child;

  const AppStartGate({
    Key? key,
    required this.navigatorKey,
    required this.isDetermining,
    required this.resolvedRoute,
    this.routeArguments,
    required this.hasNavigated,
    required this.onNavigated,
    required this.child,
  }) : super(key: key);

  @override
  State<AppStartGate> createState() => _AppStartGateState();
}

class _AppStartGateState extends State<AppStartGate> {
  static const Duration _minimumSplashDuration = Duration(milliseconds: 1500);
  late final DateTime _enteredAt;
  bool _hasScheduledNavigation = false;

  @override
  void initState() {
    super.initState();
    _enteredAt = DateTime.now();
    _maybeNavigate();
  }

  @override
  void didUpdateWidget(covariant AppStartGate oldWidget) {
    super.didUpdateWidget(oldWidget);

    // ✅ RE-ARM: If the parent reset hasNavigated back to false
    // (late-resolve safety net fired a second determination cycle),
    // clear our local guard so we can navigate again with the new route.
    if (!widget.hasNavigated && oldWidget.hasNavigated) {
      _hasScheduledNavigation = false;
    }

    _maybeNavigate();
  }

  void _maybeNavigate() {
    if (_hasScheduledNavigation || widget.hasNavigated) return;
    if (widget.isDetermining || widget.resolvedRoute == null) return;

    _hasScheduledNavigation = true;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      final navigator = widget.navigatorKey.currentState;
      if (navigator == null) return;

      // Respect minimum splash duration for branding
      final elapsed = DateTime.now().difference(_enteredAt);
      final remaining = elapsed >= _minimumSplashDuration
          ? Duration.zero
          : _minimumSplashDuration - elapsed;

      await Future.delayed(remaining);
      if (!mounted) return;

      navigator.pushReplacementNamed(
        widget.resolvedRoute!,
        arguments: widget.routeArguments,
      );

      widget.onNavigated();
    });
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}