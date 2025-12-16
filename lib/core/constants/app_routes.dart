import 'package:flutter/material.dart';

import '../../features/auth/screens/gender_selection_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/home/screens/home_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../screens/welcome_screen.dart';

class AppRoutes {
  AppRoutes._();

  static const String welcome = '/';
  static const String genderSelection = '/gender-selection';
  static const String login = '/login';
  static const String home = '/home';
  static const String profile = '/profile';

  /// Centralized route generator for the app.
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final name = settings.name;
    final args = settings.arguments;

    switch (name) {
      case welcome:
        return MaterialPageRoute(
          builder: (_) => const WelcomeScreen(),
          settings: settings,
        );
      case genderSelection:
        return MaterialPageRoute(
          builder: (_) => const GenderSelectionScreen(),
          settings: settings,
        );
      case login:
        final gender = (args as String?) ?? 'female';
        return MaterialPageRoute(
          builder: (_) => LoginScreen(gender: gender),
          settings: settings,
        );
      case home:
        final gender = (args as String?) ?? 'female';
        return MaterialPageRoute(
          builder: (_) => HomeScreen(gender: gender),
          settings: settings,
        );
      case profile:
        return MaterialPageRoute(
          builder: (_) => ProfileScreen(profile: args),
          settings: settings,
        );
      default:
        // Fallback to welcome for any unknown route.
        return MaterialPageRoute(
          builder: (_) => const WelcomeScreen(),
          settings: settings,
        );
    }
  }
}


