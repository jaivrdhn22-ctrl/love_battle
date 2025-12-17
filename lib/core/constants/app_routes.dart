import 'package:flutter/material.dart';

import '../../features/auth/screens/gender_selection_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/home/screens/main_tabs_screen.dart';
import '../../features/chats/screens/chat_detail_screen.dart';
import '../../features/profile/models/profile_model.dart';
import '../../features/profile/screens/full_profile_screen.dart';
import '../../features/profile/screens/my_profile_screen.dart';
import '../../screens/welcome_screen.dart';

class AppRoutes {
  AppRoutes._();

  static const String welcome = '/';
  static const String genderSelection = '/gender-selection';
  static const String login = '/login';
  static const String home = '/home';
  static const String myProfile = '/my-profile';
  static const String profile = '/profile';
  static const String chatDetail = '/chat-detail';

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
          builder: (_) => MainTabsScreen(gender: gender),
          settings: settings,
        );
      case myProfile:
        return MaterialPageRoute(
          builder: (_) => const MyProfileScreen(),
          settings: settings,
        );
      case profile:
        final AmityProfile profile = args is FullProfileArgs
            ? args.profile
            : args is AmityProfile
                ? args
                : const AmityProfile(
                    id: 'fallback',
                    name: 'Amity Student',
                    branch: 'B.Tech',
                    year: '3rd Year',
                    imageUrl:
                        'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
                    bio: 'LoveBattle profile.',
                    interests: ['Campus', 'Clubs', 'Sports'],
                  );
        final resolvedArgs = FullProfileArgs(profile: profile);
        return MaterialPageRoute(
          builder: (_) => FullProfileScreen(args: resolvedArgs),
          settings: settings,
        );
      case chatDetail:
        final AmityProfile profile = args is ChatDetailArgs
            ? args.profile
            : args is AmityProfile
                ? args
                : const AmityProfile(
                    id: 'fallback-chat',
                    name: 'Amity Match',
                    branch: 'B.Tech',
                    year: '3rd Year',
                    imageUrl:
                        'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
                    bio: 'Say hi and start chatting.',
                    interests: [],
                  );
        final resolvedArgs = ChatDetailArgs(profile: profile);
        return MaterialPageRoute(
          builder: (_) => ChatDetailScreen(args: resolvedArgs),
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


