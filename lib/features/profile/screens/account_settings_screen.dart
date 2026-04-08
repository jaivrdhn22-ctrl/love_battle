import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/constants/app_colors.dart';

class AccountSettingsScreen extends StatefulWidget {
  const AccountSettingsScreen({super.key});

  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  // Mock data - in production, these would come from a service/state management
  final String _email = 'user@example.com';
  final String _phone = '+1 (555) 123-4567';
  bool _phoneLoginEnabled = true;
  bool _emailLoginEnabled = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        title: Text(
          'Account Settings',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(AppUI.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Account Info Section
              _buildAccountInfoSection(theme),
              SizedBox(height: AppUI.md),

              // Login Methods Section
              _buildLoginMethodsSection(theme),
              SizedBox(height: AppUI.md),

              // Deactivate Account Section
              _buildDeactivateAccountSection(theme),
              SizedBox(height: AppUI.md),

              // Delete Account Section (Danger Zone)
              _buildDeleteAccountSection(theme),
              SizedBox(height: AppUI.xl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAccountInfoSection(ThemeData theme) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppUI.r20),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(AppUI.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.person_outline_rounded,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                SizedBox(width: AppUI.sm),
                Text(
                  'Account Info',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            SizedBox(height: AppUI.md),
            Divider(color: theme.colorScheme.outlineVariant),
            SizedBox(height: AppUI.sm),
            // Email
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.email_outlined,
                size: 22,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              title: Text(
                'Email',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
              subtitle: Padding(
                padding: EdgeInsets.only(top: AppUI.xs),
                child: Text(
                  _email,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            SizedBox(height: AppUI.xs),
            // Phone
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.phone_outlined,
                size: 22,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              title: Text(
                'Phone',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
              subtitle: Padding(
                padding: EdgeInsets.only(top: AppUI.xs),
                child: Text(
                  _phone,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoginMethodsSection(ThemeData theme) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppUI.r20),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(AppUI.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.login_rounded,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                SizedBox(width: AppUI.sm),
                Text(
                  'Login Methods',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            SizedBox(height: AppUI.sm),
            Text(
              'Choose how you want to sign in to your account',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: AppUI.md),
            Divider(color: theme.colorScheme.outlineVariant),
            SizedBox(height: AppUI.sm),
            // Phone Login Toggle
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Icon(
                Icons.phone_android_rounded,
                size: 22,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              title: Text(
                'Phone',
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Sign in using your phone number',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              value: _phoneLoginEnabled,
              onChanged: (value) {
                setState(() {
                  _phoneLoginEnabled = value;
                });
              },
              activeColor: theme.colorScheme.primary,
            ),
            SizedBox(height: AppUI.xs),
            // Email Login Toggle
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Icon(
                Icons.email_rounded,
                size: 22,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              title: Text(
                'Email',
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Sign in using your email address',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              value: _emailLoginEnabled,
              onChanged: (value) {
                setState(() {
                  _emailLoginEnabled = value;
                });
              },
              activeColor: theme.colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeactivateAccountSection(ThemeData theme) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppUI.r20),
        side: BorderSide(
          color: Colors.orange.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(AppUI.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.pause_circle_outline_rounded,
                  size: 20,
                  color: Colors.orange.shade700,
                ),
                SizedBox(width: AppUI.sm),
                Text(
                  'Deactivate Account',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Colors.orange.shade700,
                  ),
                ),
              ],
            ),
            SizedBox(height: AppUI.sm),
            Text(
              'Temporarily disable your account. You can reactivate it anytime by signing in again.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: AppUI.md),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  // UI only - no backend logic
                  _showDeactivateConfirmation(context, theme);
                },
                icon: Icon(
                  Icons.pause_circle_outline_rounded,
                  size: 18,
                ),
                label: Text('Deactivate Account'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.orange.shade700,
                  side: BorderSide(
                    color: Colors.orange.shade300,
                    width: 1.5,
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: AppUI.md,
                    vertical: AppUI.sm,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppUI.r16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeleteAccountSection(ThemeData theme) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppUI.r20),
        side: BorderSide(
          color: AppColors.error.withOpacity(0.3),
          width: 1.5,
        ),
      ),
      color: AppColors.error.withOpacity(0.04),
      child: Padding(
        padding: EdgeInsets.all(AppUI.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 20,
                  color: AppColors.error,
                ),
                SizedBox(width: AppUI.sm),
                Text(
                  'Delete Account',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.error,
                  ),
                ),
              ],
            ),
            SizedBox(height: AppUI.sm),
            Text(
              'Permanently delete your account and all associated data. This action cannot be undone.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: AppUI.md),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  // UI only - no backend logic
                  _showDeleteConfirmation(context, theme);
                },
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                ),
                label: Text('Delete Account'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: AppColors.onError,
                  elevation: 0,
                  padding: EdgeInsets.symmetric(
                    horizontal: AppUI.md,
                    vertical: AppUI.sm,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppUI.r16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeactivateConfirmation(BuildContext context, ThemeData theme) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppUI.r20),
        ),
        title: Row(
          children: [
            Icon(
              Icons.pause_circle_outline_rounded,
              color: Colors.orange.shade700,
              size: 24,
            ),
            SizedBox(width: AppUI.sm),
            Expanded(
              child: Text(
                'Deactivate Account',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Your account will be temporarily disabled. You can reactivate it anytime by signing in again.',
          style: theme.textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => AppNavigator.pop(context),
            child: Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () {
              AppNavigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Account deactivation would be processed here'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.orange.shade700,
              side: BorderSide(color: Colors.orange.shade300),
            ),
            child: Text('Deactivate'),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmation(BuildContext context, ThemeData theme) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppUI.r20),
        ),
        title: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: AppColors.error,
              size: 24,
            ),
            SizedBox(width: AppUI.sm),
            Expanded(
              child: Text(
                'Delete Account',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.error,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This action cannot be undone. All your data will be permanently deleted, including:',
              style: theme.textTheme.bodyMedium,
            ),
            SizedBox(height: AppUI.sm),
            Padding(
              padding: EdgeInsets.only(left: AppUI.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDeleteItem(theme, 'Profile and photos'),
                  _buildDeleteItem(theme, 'Matches and conversations'),
                  _buildDeleteItem(theme, 'Preferences and settings'),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => AppNavigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              AppNavigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Account deletion would be processed here'),
                  backgroundColor: AppColors.error,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.onError,
            ),
            child: Text('Delete Forever'),
          ),
        ],
      ),
    );
  }

  Widget _buildDeleteItem(ThemeData theme, String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: AppUI.xs),
      child: Row(
        children: [
          Icon(
            Icons.remove_circle_outline,
            size: 16,
            color: AppColors.error.withOpacity(0.7),
          ),
          SizedBox(width: AppUI.xs),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

