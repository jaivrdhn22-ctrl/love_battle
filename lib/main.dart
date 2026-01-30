import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/constants/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'shared/services/auth_service.dart';
import 'shared/services/presence_service.dart';
import 'shared/services/chat_service.dart';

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

  runApp(const AmorApp());
}

class AmorApp extends StatefulWidget {
  const AmorApp({super.key});

  @override
  State<AmorApp> createState() => _AmorAppState();
}

class _AmorAppState extends State<AmorApp> {
  final AuthService _authService = AuthService();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  bool _hasHandledInitialAuth = false;
  StreamSubscription? _authStateSubscription;

  @override
  void initState() {
    super.initState();

    // 🔧 ONE-TIME CHAT MIGRATION (MANDATORY)
    // Fixes old chat documents missing lastMessageAt
    // Prevents "Error loading chats"
    ChatService().migrateOldChats();

    // Gate: Only process first auth state emission for initial route decision
    // Ignore all subsequent auth state changes to prevent iOS navigation override
    // This prevents authStateChanges emission after OTP verification from causing
    // navigation back to initial screen on iOS
    _authStateSubscription = _authService.authStateChanges.listen((user) {
      if (!_hasHandledInitialAuth) {
        _hasHandledInitialAuth = true;
        // Initial route is always brandPriming, regardless of auth state
        // This preserves existing behavior - no navigation needed here
        // Cancel subscription immediately after first emission to prevent iOS issues
        _authStateSubscription?.cancel();
        _authStateSubscription = null;
      }
      // After initial check, completely ignore all subsequent auth state changes
      // Manual navigation in VerificationScreen and other screens will handle onboarding
      // This prevents iOS from jumping back to initial screen after OTP verification
    });
    
    // Debug presence creation - fire-and-forget
    PresenceService().debugCreatePresence();
  }

  @override
  void dispose() {
    // Ensure subscription is cancelled on dispose
    _authStateSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Amor',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      // ✅ CRITICAL FIX: Use AppRoutes.root instead of AppRoutes.brandPriming
      // iOS always respects '/' as the true root route
      // When Firebase auth rebuilds on iOS, the system navigates to '/'
      // Now '/' is mapped to BrandPrimingScreen (minimal, auth-agnostic screen)
      // This prevents navigation stack resetting to WelcomeScreen
      initialRoute: AppRoutes.root,
      onGenerateRoute: AppRoutes.onGenerateRoute,
    );
  }
}