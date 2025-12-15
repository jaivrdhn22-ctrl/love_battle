import 'package:flutter/material.dart';
import 'core/constants/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/screens/gender_selection_screen.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/home/screens/home_screen.dart';
import 'features/profile/screens/profile_screen.dart';
import 'screens/welcome_screen.dart';

void main() {
  runApp(const LoveBattleApp());
}

class LoveBattleApp extends StatelessWidget {
  const LoveBattleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'LoveBattle',
      theme: AppTheme.lightTheme,
      initialRoute: AppRoutes.welcome,
      routes: {
        AppRoutes.welcome: (context) => const WelcomeScreen(),
        AppRoutes.genderSelection: (context) =>
            const GenderSelectionScreen(),
        AppRoutes.profile: (context) => const ProfileScreen(),
      },
      onGenerateRoute: (settings) {
        if (settings.name == AppRoutes.home) {
          final userType = (settings.arguments as String?) ?? 'female';
          return MaterialPageRoute(
            builder: (_) => HomeScreen(userType: userType),
          );
        }

        if (settings.name == AppRoutes.login) {
          final gender = (settings.arguments as String?) ?? 'female';
          return MaterialPageRoute(
            builder: (_) => LoginScreen(gender: gender),
          );
        }

        return null;
      },
    );
  }
}
