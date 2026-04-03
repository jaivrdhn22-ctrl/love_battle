import 'package:flutter/material.dart';
import '../navigation/app_transitions.dart';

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
      return AppTransitions.fadeSlide(const VerificationScreen());
    }

    switch (name) {
      case root: // ✅ ADDED: root route now points to BrandPrimingScreen
        return AppTransitions.fadeSlide(const BrandPrimingScreen());
      case brandPriming:
        return AppTransitions.fadeSlide(const BrandPrimingScreen());
      case welcome: // ✅ UPDATED: Now separate route
        return AppTransitions.fadeSlide(const WelcomeScreen());
      case amorAutoPass: // ✅ ADDED: Auto-pass route for returning users
        return AppTransitions.fadeSlide(const WelcomeScreen(autoPass: true));
      case verification:
        return AppTransitions.fadeSlide(const VerificationScreen());
      case emailVerification:
        return AppTransitions.fadeSlide(const EmailVerificationScreen());
      case genderSelection:
        return AppTransitions.fadeSlide(const GenderSelectionScreen());
      case profileSetup:
        return AppTransitions.fadeSlide(const ProfileBasicsScreen());
      case photoUploadPremium:
        return AppTransitions.fadeSlide(const PhotoUploadPremiumScreen());
      case interests:
        return AppTransitions.fadeSlide(const InterestsScreen());
      case universe:
        return AppTransitions.fadeSlide(const UniverseScreen());
      case honestPriming:
        return AppTransitions.fadeSlide(const HonestPrimingScreen());
      case login:
        final gender = (args as String?) ?? 'female';
        return AppTransitions.fadeSlide(LoginScreen(gender: gender));
      case home:
        final gender = (args as String?) ?? 'female';
        return AppTransitions.fadeSlide(MainTabsScreen(gender: gender));
      case myProfile:
        return AppTransitions.fadeSlide(const MyProfileScreen());
      case accountSettings:
        return AppTransitions.fadeSlide(const AccountSettingsScreen());
      case privacyVisibility:
        return AppTransitions.fadeSlide(const PrivacyVisibilityScreen());
      case AppRoutes.settings:
        return AppTransitions.fadeSlide(const SettingsScreen());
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
        return AppTransitions.fadeSlide(FullProfileScreen(args: resolvedArgs));
      case photoViewer:
        final PhotoViewerArgs photoViewerArgs = args is PhotoViewerArgs
            ? args
            : const PhotoViewerArgs(photos: [], initialIndex: 0);
        return AppTransitions.fadeSlide(PhotoViewerScreen(args: photoViewerArgs));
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
        return AppTransitions.fadeSlide(ChatDetailScreen(args: resolvedArgs));
      case profilePreview:
        return AppTransitions.fadeSlide(const ProfilePreviewScreen());
      case faceVerification:
        return AppTransitions.fadeSlide(const FaceVerificationScreen());
      case faceVerificationTransition:
        return AppTransitions.fadeSlide(const FaceVerificationTransitionScreen());
      case soulmateQuestions:
        return AppTransitions.fadeSlide(const SoulmateQuestionsScreen());
      case soulmateGuessGame:
        final profileId = args is String ? args : null;
        return AppTransitions.fadeSlide(
          SoulmateGuessGameScreen(destinyProfileId: profileId),
        );
      case profileMusicOnboarding:
        return AppTransitions.fadeSlide(const ProfileMusicOnboardingScreen());
      default:
        // Fallback to brand priming for any unknown route.
        return AppTransitions.fadeSlide(const BrandPrimingScreen());
    }
  }
}
