import 'package:flutter/material.dart';

import '../../features/auth/screens/brand_priming_screen.dart';
import '../../features/auth/screens/email_verification_screen.dart';
import '../../features/auth/screens/gender_selection_screen.dart';
import '../../features/auth/screens/honest_priming_screen.dart';
import '../../features/auth/screens/interests_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/photo_upload_premium_screen.dart';
import '../../features/auth/screens/profile_setup_screen.dart' show ProfileBasicsScreen;
import '../../features/auth/screens/profile_music_onboarding_screen.dart';
import '../../features/auth/screens/universe_screen.dart';
import '../../features/auth/screens/verification_screen.dart';
import '../../features/home/screens/main_tabs_screen.dart';
import '../../features/chats/screens/chat_detail_screen.dart';
import '../../features/profile/models/profile_model.dart';
import '../../features/profile/screens/full_profile_screen.dart';
import '../../features/profile/screens/photo_viewer_screen.dart';
import '../../features/profile/screens/account_settings_screen.dart';
import '../../features/profile/screens/my_profile_screen.dart';
import '../../features/profile/screens/privacy_visibility_screen.dart';
import '../../features/profile/screens/profile_preview_screen.dart';
import '../../features/profile/screens/settings_screen.dart';
import '../../features/soulmate/screens/soulmate_questions_screen.dart';
import '../../features/soulmate/screens/soulmate_guess_game_screen.dart';
import '../../features/verification/screens/face_verification_screen.dart';
import '../../features/verification/screens/face_verification_transition_screen.dart';
import '../../screens/welcome_screen.dart';
import '../../shared/services/auth_service.dart';

class AppRoutes {
  AppRoutes._();

  static const String brandPriming = '/brand-priming';
  static const String root = '/'; // ✅ Changed: root route is now brandPriming
  static const String welcome = '/welcome'; // ✅ Changed: separate route for welcome screen
  static const String amorAutoPass = '/amor-auto-pass'; // ✅ ADDED: Auto-pass route for returning users
  static const String verification = '/verification';
  static const String emailVerification = '/email-verification';
  static const String genderSelection = '/gender-selection';
  static const String profileSetup = '/profile-setup';
  static const String photoUploadPremium = '/photo-upload-premium';
  static const String interests = '/interests';
  static const String universe = '/universe';
  static const String honestPriming = '/honest-priming';
  static const String login = '/login';
  static const String home = '/home';
  static const String myProfile = '/my-profile';
  static const String accountSettings = '/account-settings';
  static const String privacyVisibility = '/privacy-visibility';
  static const String settings = '/settings';
  static const String profile = '/profile';
  static const String photoViewer = '/photo-viewer';
  static const String chatDetail = '/chat-detail';
  static const String profilePreview = '/profile-preview';
  static const String faceVerification = '/face-verification';
  static const String faceVerificationTransition = '/face-verification-transition';
  static const String soulmateQuestions = '/soulmate-questions';
  static const String soulmateGuessGame = '/soulmate-guess-game';
  static const String profileMusicOnboarding = '/profile-music-onboarding';

  /// Centralized route generator for the app.
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final name = settings.name;
    final args = settings.arguments;

    // Navigation guard: Prevent iOS Firebase PhoneAuth from resetting navigation
    // during OTP verification by redirecting to VerificationScreen if OTP flow is active
    if (name == root && AuthService().isHandlingOtpFlow == true) {
      return MaterialPageRoute(
        builder: (_) => const VerificationScreen(),
        settings: settings,
      );
    }

    switch (name) {
      case root: // ✅ ADDED: root route now points to BrandPrimingScreen
        return MaterialPageRoute(
          builder: (_) => const BrandPrimingScreen(),
          settings: settings,
        );
      case brandPriming:
        return MaterialPageRoute(
          builder: (_) => const BrandPrimingScreen(),
          settings: settings,
        );
      case welcome: // ✅ UPDATED: Now separate route
        return MaterialPageRoute(
          builder: (_) => const WelcomeScreen(),
          settings: settings,
        );
      case amorAutoPass: // ✅ ADDED: Auto-pass route for returning users
        return MaterialPageRoute(
          builder: (_) => const WelcomeScreen(autoPass: true),
          settings: settings,
        );
      case verification:
        return PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const VerificationScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(1.0, 0.0);
            const end = Offset.zero;
            const curve = Curves.easeInOut;
            var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
            var offsetAnimation = animation.drive(tween);
            return SlideTransition(position: offsetAnimation, child: child);
          },
          settings: settings,
        );
      case emailVerification:
        return PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const EmailVerificationScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(1.0, 0.0);
            const end = Offset.zero;
            const curve = Curves.easeInOut;
            var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
            var offsetAnimation = animation.drive(tween);
            return SlideTransition(position: offsetAnimation, child: child);
          },
          settings: settings,
        );
      case genderSelection:
        return PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const GenderSelectionScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(1.0, 0.0);
            const end = Offset.zero;
            const curve = Curves.easeInOut;
            var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
            var offsetAnimation = animation.drive(tween);
            return SlideTransition(position: offsetAnimation, child: child);
          },
          settings: settings,
        );
      case profileSetup:
        return PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const ProfileBasicsScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(1.0, 0.0);
            const end = Offset.zero;
            const curve = Curves.easeInOut;
            var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
            var offsetAnimation = animation.drive(tween);
            return SlideTransition(position: offsetAnimation, child: child);
          },
          settings: settings,
        );
      case photoUploadPremium:
        return PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const PhotoUploadPremiumScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(1.0, 0.0);
            const end = Offset.zero;
            const curve = Curves.easeInOut;
            var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
            var offsetAnimation = animation.drive(tween);
            return SlideTransition(position: offsetAnimation, child: child);
          },
          settings: settings,
        );
      case interests:
        return PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const InterestsScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(1.0, 0.0);
            const end = Offset.zero;
            const curve = Curves.easeInOut;
            var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
            var offsetAnimation = animation.drive(tween);
            return SlideTransition(position: offsetAnimation, child: child);
          },
          settings: settings,
        );
      case universe:
        return MaterialPageRoute(
          builder: (_) => const UniverseScreen(),
          settings: settings,
        );
      case honestPriming:
        return MaterialPageRoute(
          builder: (_) => const HonestPrimingScreen(),
          settings: settings,
        );
      case login:
        final gender = (args as String?) ?? 'female';
        return PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => LoginScreen(gender: gender),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(1.0, 0.0);
            const end = Offset.zero;
            const curve = Curves.easeInOut;
            var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
            var offsetAnimation = animation.drive(tween);
            return SlideTransition(position: offsetAnimation, child: child);
          },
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
      case accountSettings:
        return MaterialPageRoute(
          builder: (_) => const AccountSettingsScreen(),
          settings: settings,
        );
      case privacyVisibility:
        return PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const PrivacyVisibilityScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(1.0, 0.0);
            const end = Offset.zero;
            const curve = Curves.easeOut;
            var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
            var offsetAnimation = animation.drive(tween);
            return SlideTransition(position: offsetAnimation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 300),
          settings: settings,
        );
      case AppRoutes.settings:
        return PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const SettingsScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(1.0, 0.0);
            const end = Offset.zero;
            const curve = Curves.easeOut;
            var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
            var offsetAnimation = animation.drive(tween);
            return SlideTransition(position: offsetAnimation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 300),
          settings: settings,
        );
      case profile:
        final FullProfileArgs resolvedArgs = args is FullProfileArgs
            ? args
            : args is AmityProfile
                ? FullProfileArgs(profile: args)
                : FullProfileArgs(
                    profile: const AmityProfile(
                      id: 'fallback',
                      name: 'Amity Student',
                      branch: 'B.Tech',
                      year: '3rd Year',
                      imageUrl:
                          'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
                      bio: 'Amor profile.',
                      interests: ['Campus', 'Clubs', 'Sports'],
                    ),
                  );
        return MaterialPageRoute(
          builder: (_) => FullProfileScreen(args: resolvedArgs),
          settings: settings,
        );
      case photoViewer:
        final PhotoViewerArgs photoViewerArgs = args is PhotoViewerArgs
            ? args
            : const PhotoViewerArgs(photos: [], initialIndex: 0);
        return MaterialPageRoute(
          builder: (_) => PhotoViewerScreen(args: photoViewerArgs),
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
      case profilePreview:
        return MaterialPageRoute(
          builder: (_) => const ProfilePreviewScreen(),
          settings: settings,
        );
      case faceVerification:
        return PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const FaceVerificationScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(1.0, 0.0);
            const end = Offset.zero;
            const curve = Curves.easeInOut;
            var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
            var offsetAnimation = animation.drive(tween);
            return SlideTransition(position: offsetAnimation, child: child);
          },
          settings: settings,
        );
      case faceVerificationTransition:
        return MaterialPageRoute(
          builder: (_) => const FaceVerificationTransitionScreen(),
          settings: settings,
        );
      case soulmateQuestions:
        return PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const SoulmateQuestionsScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(1.0, 0.0);
            const end = Offset.zero;
            const curve = Curves.easeInOut;
            var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
            var offsetAnimation = animation.drive(tween);
            return SlideTransition(position: offsetAnimation, child: child);
          },
          settings: settings,
        );
      case soulmateGuessGame:
        final profileId = args is String ? args : null;
        return MaterialPageRoute(
          builder: (_) => SoulmateGuessGameScreen(destinyProfileId: profileId),
          settings: settings,
        );
      case profileMusicOnboarding:
        return PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              const ProfileMusicOnboardingScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(1.0, 0.0);
            const end = Offset.zero;
            const curve = Curves.easeInOut;
            var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
            var offsetAnimation = animation.drive(tween);
            return SlideTransition(position: offsetAnimation, child: child);
          },
          settings: settings,
        );
      default:
        // Fallback to brand priming for any unknown route.
        return MaterialPageRoute(
          builder: (_) => const BrandPrimingScreen(),
          settings: settings,
        );
    }
  }
}