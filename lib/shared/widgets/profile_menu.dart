import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import '../../core/constants/app_routes.dart';
import '../../core/theme/theme.dart';
import '../../core/state/user_state.dart';
import '../../shared/services/auth_service.dart';
import '../../features/profile/models/profile_model.dart';

/// Profile Menu Icon with Dropdown
/// Shows Edit Profile and Logout options
class ProfileMenuIcon extends StatelessWidget {
  const ProfileMenuIcon({
    super.key,
    this.onEditProfile,
    this.onLogout,
  });

  final VoidCallback? onEditProfile;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AmityProfile>(
      valueListenable: userProfileNotifier,
      builder: (context, profile, _) {
        final avatarUrl = profile.primaryPhotoUrl.trim();
        return PopupMenuButton<String>(
          offset: const Offset(0, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppThemeKit.radius16),
          ),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withOpacity(0.8),
                width: 2,
              ),
              image: avatarUrl.isNotEmpty
                  ? DecorationImage(
                      image: NetworkImage(avatarUrl),
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            child: avatarUrl.isEmpty
                ? Icon(
                    Icons.person,
                    color: Colors.white.withOpacity(0.8),
                    size: 24,
                  )
                : null,
          ),
          onSelected: (value) {
            switch (value) {
              case 'edit':
                if (onEditProfile != null) {
                  onEditProfile!();
                } else {
                  AppNavigator.pushNamed(context, AppRoutes.myProfile);
                }
                break;
              case 'logout':
                if (onLogout != null) {
                  onLogout!();
                } else {
                  _handleLogout(context);
                }
                break;
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem<String>(
              value: 'edit',
              child: Row(
                children: [
                  Icon(
                    Icons.edit_rounded,
                    size: 20,
                    color: AppThemeKit.textPrimary,
                  ),
                  const SizedBox(width: AppThemeKit.spacingSM),
                  Text(
                    'Edit Profile',
                    style: AppThemeKit.bodyMedium(context),
                  ),
                ],
              ),
            ),
            PopupMenuItem<String>(
              value: 'logout',
              child: Row(
                children: [
                  Icon(
                    Icons.logout_rounded,
                    size: 20,
                    color: AppThemeKit.error,
                  ),
                  const SizedBox(width: AppThemeKit.spacingSM),
                  Text(
                    'Logout',
                    style: AppThemeKit.bodyMedium(context).copyWith(
                      color: AppThemeKit.error,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _handleLogout(BuildContext context) async {
    final authService = AuthService();
    try {
      await authService.signOut();
      if (context.mounted) {
        AppNavigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.welcome,
          (route) => false,
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error logging out: ${e.toString()}'),
            backgroundColor: AppThemeKit.error,
          ),
        );
      }
    }
  }
}

