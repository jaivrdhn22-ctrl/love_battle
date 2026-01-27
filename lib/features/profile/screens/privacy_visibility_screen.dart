import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/constants/app_ui.dart';
import '../../../shared/services/presence_service.dart';

class PrivacyVisibilityScreen extends StatefulWidget {
  const PrivacyVisibilityScreen({super.key});

  @override
  State<PrivacyVisibilityScreen> createState() => _PrivacyVisibilityScreenState();
}

class _PrivacyVisibilityScreenState extends State<PrivacyVisibilityScreen> {
  // Default all toggles to ON
  bool _showProfileInDiscover = true;
  bool _pauseProfile = false;
  bool _showOnlineStatus = true;
  bool _allowMessagesFromMatchesOnly = true;
  
  final PresenceService _presenceService = PresenceService();

  @override
  void initState() {
    super.initState();
    _loadShowOnlineStatus();
  }

  Future<void> _loadShowOnlineStatus() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _showOnlineStatus = prefs.getBool('showOnlineStatus') ?? true;
    });
  }

  Future<void> _saveShowOnlineStatus(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('showOnlineStatus', value);
    // Persist to Firestore
    _presenceService.updateShowOnlineStatus(value);
  }

  void _showTurnOffOnlineStatusConfirmation(BuildContext context, ThemeData theme) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppUI.r20),
        ),
        title: Text(
          'Turn off online status?',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'If you turn this off, you won\'t be able to see when others are online or recently active.',
          style: theme.textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () {
              // Cancel - revert toggle to ON
              setState(() {
                _showOnlineStatus = true;
              });
              Navigator.of(context).pop();
            },
            child: Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () {
              // Turn Off - save false
              _saveShowOnlineStatus(false);
              Navigator.of(context).pop();
            },
            child: Text('Turn Off'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: theme.colorScheme.background,
        title: Text(
          'Privacy & Visibility',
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
              // Profile Visibility Section
              _buildProfileVisibilitySection(theme),
              SizedBox(height: AppUI.md),

              // Privacy & Messaging Section
              _buildPrivacyMessagingSection(theme),
              SizedBox(height: AppUI.xl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileVisibilitySection(ThemeData theme) {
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
                  Icons.visibility_rounded,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                SizedBox(width: AppUI.sm),
                Text(
                  'Profile Visibility',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            SizedBox(height: AppUI.sm),
            Text(
              'Control who can discover and see your profile',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: AppUI.md),
            Divider(color: theme.colorScheme.outlineVariant),
            SizedBox(height: AppUI.sm),
            // Show profile in Discover toggle
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Icon(
                Icons.explore_rounded,
                size: 22,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              title: Text(
                'Show profile in Discover',
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Let others find and view your profile',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              value: _showProfileInDiscover,
              onChanged: (value) {
                setState(() {
                  _showProfileInDiscover = value;
                });
              },
              activeColor: theme.colorScheme.primary,
            ),
            SizedBox(height: AppUI.xs),
            // Pause profile toggle
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Icon(
                Icons.pause_circle_outline_rounded,
                size: 22,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              title: Text(
                'Pause profile',
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Temporarily hide your profile from everyone',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              value: _pauseProfile,
              onChanged: (value) {
                setState(() {
                  _pauseProfile = value;
                });
              },
              activeColor: theme.colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrivacyMessagingSection(ThemeData theme) {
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
                  Icons.lock_outline_rounded,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                SizedBox(width: AppUI.sm),
                Text(
                  'Privacy & Messaging',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            SizedBox(height: AppUI.sm),
            Text(
              'Manage your privacy and who can contact you',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: AppUI.md),
            Divider(color: theme.colorScheme.outlineVariant),
            SizedBox(height: AppUI.sm),
            // Show online status toggle
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Icon(
                Icons.circle_outlined,
                size: 22,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              title: Text(
                'Show online status',
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Let others see when you\'re active',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              value: _showOnlineStatus,
              onChanged: (value) {
                if (value) {
                  // Turning ON - save immediately
                  setState(() {
                    _showOnlineStatus = value;
                  });
                  _saveShowOnlineStatus(value);
                } else {
                  // Turning OFF - show confirmation dialog
                  setState(() {
                    _showOnlineStatus = value;
                  });
                  _showTurnOffOnlineStatusConfirmation(context, theme);
                }
              },
              activeColor: theme.colorScheme.primary,
            ),
            SizedBox(height: AppUI.xs),
            // Allow messages from matches only toggle
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Icon(
                Icons.chat_bubble_outline_rounded,
                size: 22,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              title: Text(
                'Allow messages from matches only',
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Only people you\'ve matched with can message you',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              value: _allowMessagesFromMatchesOnly,
              onChanged: (value) {
                setState(() {
                  _allowMessagesFromMatchesOnly = value;
                });
              },
              activeColor: theme.colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }
}

