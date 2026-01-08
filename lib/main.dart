import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/constants/app_routes.dart';
import 'core/theme/app_theme.dart';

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

class AmorApp extends StatelessWidget {
  const AmorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Amor',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: AppRoutes.brandPriming,
      onGenerateRoute: AppRoutes.onGenerateRoute,
    );
  }
}

