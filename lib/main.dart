import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'core/constants/app_routes.dart';
import 'core/config/dev_flags.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'core/ui/global_background.dart';
import 'screens/splash_screen.dart';
import 'screens/welcome_screen.dart';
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
  } catch (_) {}

  // Supabase
  await Supabase.initialize(
    url: 'https://lxhagvduohgcmgtdoyoh.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imx4aGFndmR1b2hnY21ndGRveW9oIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjY3Mzg0NTgsImV4cCI6MjA4MjMxNDQ1OH0.oz0CushLv_gsGq_rWHADGl49j1k9mErYlCMQoF0N3z4',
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

  @override
  void initState() {
    super.initState();

    // 🔧 ONE-TIME CHAT MIGRATION (MANDATORY)
    // Fixes old chat documents missing lastMessageAt
    // Prevents "Error loading chats"
    ChatService().migrateOldChats();

    // Determine initial route based on auth state and profile existence
    _determineInitialRoute();

    // ✅ PRODUCTION-SAFE AUTH LISTENER
    // Listen for auth changes AFTER initial route is determined
    // Only handles logout scenarios, not initial routing
    _authStateSubscription = _authService.authStateChanges.listen((user) {
      // 🚫 Ignore auth changes during cold start route determination
      if (_isDeterminingRoute) return;

      if (user == null) {
        // ✅ Handle logout: Stop presence tracking and navigate to welcome
        PresenceService().dispose();
        _navigatorKey.currentState?.pushNamedAndRemoveUntil(
          AppRoutes.welcome,
          (_) => false,
        );
      } else {
        // ✅ Handle login (or session restore): Start presence tracking
        PresenceService().initialize();
      }
    });

    // ✅ Initialize PresenceService if user is logged in at startup
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      PresenceService().initialize();
    }
  }

  /// Determine initial route based on auth state and onboarding step
  /// Face verification is mandatory before soulmate questions
  Future<void> _determineInitialRoute() async {
    final user = FirebaseAuth.instance.currentUser;
    
    if (user == null) {
      _initialRoute = AppRoutes.welcome;
      _isDeterminingRoute = false;
      if (mounted) setState(() {});
      return;
    }

    final userService = UserService();
    final userData = await userService.getCurrentUserData();
    
    if (userData == null) {
      // Fail-safe: user is authenticated but Firestore data not loaded yet
      _initialRoute = AppRoutes.home;
    } else {
      final gender = userData['gender'] ?? 'female';
      final faceVerified = userData['faceVerified'] == true;
      final qCompleted = userData['q_completed'] == true;
      final interestsCompleted = userData['interestsCompleted'] == true;
      
      // Get profile photo - check both photoUrls and profilePhotoUrl
      final photoUrls = (userData['photoUrls'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList();
      final profilePhotoUrl = userData['profilePhotoUrl']?.toString();
      final hasProfilePhoto = (photoUrls != null && photoUrls.isNotEmpty) || 
                             (profilePhotoUrl != null && profilePhotoUrl.isNotEmpty);

      // 🚨 FACE VERIFICATION FIRST
      // TEMPORARY BYPASS: If DevFlags.disableFaceVerification is true, skip face verification
      final shouldRequireFaceVerification = !DevFlags.disableFaceVerification && (!faceVerified || !hasProfilePhoto);
      if (shouldRequireFaceVerification) {
        _initialRoute = AppRoutes.faceVerification;
      }
      // 🚨 AFTER FACE VERIFY → INTERESTS
      else if (!interestsCompleted) {
        _initialRoute = AppRoutes.interests;
      }
      // 🚨 AFTER INTERESTS → 12 QUESTIONS
      else if (!qCompleted) {
        _initialRoute = AppRoutes.soulmateQuestions;
      }
      // 🚨 ALL COMPLETE → HOME
      else {
        _initialRoute = AppRoutes.home;
        _routeArguments = gender;

        // 💎 SAFE SOULMATE COUNT CALCULATION ON APP ENTRY
        // Runs only after onboarding + face verification complete
        // Does NOT block UI or navigation
        Future.microtask(() async {
          try {
            await UserService().updateSoulmateLinkedCount();
          } catch (_) {
            // Silent fail-safe (never crash app)
          }
        });
      }
    }
    
    _isDeterminingRoute = false;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    // ✅ Clean up PresenceService
    PresenceService().dispose();
    
    // Ensure subscription is cancelled on dispose
    _authStateSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ThemeController>();

    // ✅ SINGLE MaterialApp - NO FLICKER
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Amor',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: controller.themeMode,
      home: const SplashScreen(autoNavigateToWelcome: false),
      onGenerateRoute: AppRoutes.onGenerateRoute,
      builder: (context, child) {
        // AppStartGate handles navigation invisibly in the background
        return GlobalBackground(
          child: AppStartGate(
            navigatorKey: _navigatorKey,
            isDetermining: _isDeterminingRoute,
            resolvedRoute: _initialRoute,
            routeArguments: _routeArguments,
            child: child ?? const SplashScreen(autoNavigateToWelcome: false),
          ),
        );
      },
    );
  }
}

/// 🔒 ROCK-SOLID GATE WIDGET WITH ONE-TIME NAVIGATION GUARD
/// Prevents any route from building before decision is made
/// Ensures navigation happens exactly once
/// Invisibly handles navigation while BootShellScreen is displayed
class AppStartGate extends StatefulWidget {
  final GlobalKey<NavigatorState> navigatorKey;
  final bool isDetermining;
  final String? resolvedRoute;
  final Object? routeArguments;
  final Widget child;

  const AppStartGate({
    Key? key,
    required this.navigatorKey,
    required this.isDetermining,
    required this.resolvedRoute,
    this.routeArguments,
    required this.child,
  }) : super(key: key);

  @override
  State<AppStartGate> createState() => _AppStartGateState();
}

class _AppStartGateState extends State<AppStartGate> {
  static const Duration _minimumSplashDuration = Duration(milliseconds: 3000);
  bool _hasNavigated = false;
  late final DateTime _enteredAt;

  @override
  void initState() {
    super.initState();
    _enteredAt = DateTime.now();
  }

  @override
  void didUpdateWidget(covariant AppStartGate oldWidget) {
    super.didUpdateWidget(oldWidget);

    // 🔄 Reset navigation flag if route changes
    // This handles edge cases like:
    // - Hot restart during development
    // - Logout → re-login while app stays alive
    // - Widget rebuilds in rare lifecycle scenarios
    if (oldWidget.resolvedRoute != widget.resolvedRoute) {
      _hasNavigated = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // While determining route, show child (BootShellScreen)
    if (widget.isDetermining || widget.resolvedRoute == null) {
      return widget.child;
    }

    // 🔥 Navigate ONCE AND ONLY ONCE when route is determined
    // ✅ FIXED: Use global navigatorKey instead of Navigator.of(context)
    if (!_hasNavigated) {
      final navigator = widget.navigatorKey.currentState;

      // 🧠 CRITICAL FIX:
      // Do NOT override if already inside app navigation stack
      if (navigator != null && navigator.canPop()) {
        return widget.child;
      }

      _hasNavigated = true;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final nav = widget.navigatorKey.currentState;
          if (nav != null) {
            final elapsed = DateTime.now().difference(_enteredAt);
            final remaining = elapsed >= _minimumSplashDuration
                ? Duration.zero
                : _minimumSplashDuration - elapsed;

            Future.delayed(remaining, () {
              if (!mounted) return;
              final targetNav = widget.navigatorKey.currentState;
              if (targetNav == null) return;

              if (widget.resolvedRoute == AppRoutes.welcome) {
                targetNav.pushReplacement(
                  PageRouteBuilder(
                    transitionDuration: const Duration(milliseconds: 420),
                    reverseTransitionDuration: const Duration(milliseconds: 250),
                    pageBuilder: (_, __, ___) => const WelcomeScreen(),
                    transitionsBuilder: (_, animation, __, child) {
                      return FadeTransition(opacity: animation, child: child);
                    },
                  ),
                );
                return;
              }

              targetNav.pushReplacementNamed(
                widget.resolvedRoute!,
                arguments: widget.routeArguments,
              );
            });
          }
        }
      });
    }

    // Always return child (BootShellScreen) - no Scaffold, no Container, no spinner
    return widget.child;
  }
}