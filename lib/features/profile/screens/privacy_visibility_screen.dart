import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../shared/services/presence_service.dart';
import '../../../shared/services/user_service.dart';

class PrivacyVisibilityScreen extends StatefulWidget {
  const PrivacyVisibilityScreen({super.key});

  @override
  State<PrivacyVisibilityScreen> createState() => _PrivacyVisibilityScreenState();
}

class _PrivacyVisibilityScreenState extends State<PrivacyVisibilityScreen>
    with SingleTickerProviderStateMixin {
  // Default all toggles to ON
  bool _showProfileInDiscover = true;
  bool _pauseProfile = false;
  bool _showOnlineStatus = true;
  bool _isLoading = true;
  
  final PresenceService _presenceService = PresenceService();
  final UserService _userService = UserService();

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 280),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    ));
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    ));
    _animationController.forward();
    _loadUserSettings();
    _loadShowOnlineStatus();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  /// Load user settings from Firestore
  Future<void> _loadUserSettings() async {
    try {
      final userData = await _userService.getCurrentUserData();
      if (userData != null) {
        setState(() {
          // Load showInDiscover (default: true)
          _showProfileInDiscover = userData['showInDiscover'] as bool? ?? true;
          // Load profilePaused (default: false)
          _pauseProfile = userData['profilePaused'] as bool? ?? false;
          _isLoading = false;
        });
      } else {
        // No user data - use defaults
        setState(() {
          _showProfileInDiscover = true;
          _pauseProfile = false;
          _isLoading = false;
        });
      }
    } catch (e) {
      // On error, use defaults
      setState(() {
        _showProfileInDiscover = true;
        _pauseProfile = false;
        _isLoading = false;
      });
    }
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

  /// Save showInDiscover to Firestore
  Future<void> _saveShowInDiscover(bool value) async {
    try {
      final userDoc = _userService.currentUserDoc;
      if (userDoc != null) {
        await userDoc.update({
          'showInDiscover': value,
        });
      }
    } catch (e) {
      // Silently handle errors - premium feel, no error messages
    }
  }

  /// Save profilePaused to Firestore
  Future<void> _saveProfilePaused(bool value) async {
    try {
      final userDoc = _userService.currentUserDoc;
      if (userDoc != null) {
        await userDoc.update({
          'profilePaused': value,
        });
      }
    } catch (e) {
      // Silently handle errors - premium feel, no error messages
    }
  }


  /// Generic confirmation dialog matching the online status popup style
  Future<bool> _showConfirmationDialog({
    required String title,
    required String message,
    required String confirmButtonText,
  }) async {
    final theme = Theme.of(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppUI.r20),
        ),
        title: Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          message,
          style: theme.textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () {
              AppNavigator.pop(context, false);
            },
            child: Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () {
              AppNavigator.pop(context, true);
            },
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: AppColors.primary),
            ),
            child: Text(confirmButtonText),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        title: Text(
          'Privacy & Visibility',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 18),
                // Profile Visibility Section
                SlideTransition(
                  position: _slideAnimation,
                  child: _buildProfileVisibilitySection(theme),
                ),
                const SizedBox(height: 18),
                // Privacy & Messaging Section
                SlideTransition(
                  position: _slideAnimation,
                  child: _buildPrivacyMessagingSection(theme),
                ),
                const SizedBox(height: 30),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileVisibilitySection(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: context.colors.textPrimary.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.visibility_rounded,
                  size: 20,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 10),
                Text(
                  'Profile Visibility',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: context.colors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Manage how your profile appears to others',
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 13,
                color: context.colors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Divider(color: theme.colorScheme.outlineVariant),
            const SizedBox(height: 16),
            // Show profile in Discover toggle
            _buildToggleRow(
              theme: theme,
              icon: Icons.explore_rounded,
              title: 'Show in Discover',
              subtitle: 'Allow others to see your profile while swiping',
              value: _showProfileInDiscover,
              onChanged: _isLoading ? null : (value) async {
                HapticFeedback.selectionClick();
                
                // Show confirmation BEFORE changing state
                if (!value) {
                  // CASE 3: Turning OFF Show in Discover
                  final confirmed = await _showConfirmationDialog(
                    title: 'Hide from Discover?',
                    message: 'Your profile won\'t appear while others swipe.\nYou can still chat with existing matches.',
                    confirmButtonText: 'Hide',
                  );
                  
                  if (confirmed) {
                    setState(() {
                      _showProfileInDiscover = false;
                    });
                    _saveShowInDiscover(false);
                  }
                  // If cancelled, toggle stays as-is (no state change)
                } else {
                  // CASE 4: Turning ON Show in Discover
                  final confirmed = await _showConfirmationDialog(
                    title: 'Show profile in Discover?',
                    message: 'Your profile will be visible and you can start receiving matches.',
                    confirmButtonText: 'Enable',
                  );
                  
                  if (confirmed) {
                    setState(() {
                      _showProfileInDiscover = true;
                    });
                    _saveShowInDiscover(true);
                  }
                  // If cancelled, toggle stays as-is (no state change)
                }
              },
            ),
            const SizedBox(height: 14),
            // Pause profile toggle
            _buildToggleRow(
              theme: theme,
              icon: Icons.pause_circle_outline_rounded,
              title: 'Pause Profile',
              subtitle: 'Hide your profile and stop new matches',
              value: _pauseProfile,
              onChanged: _isLoading ? null : (value) async {
                HapticFeedback.selectionClick();
                
                // Show confirmation BEFORE changing state
                if (value) {
                  // CASE 1: Turning ON Pause Profile
                  final confirmed = await _showConfirmationDialog(
                    title: 'Pause your profile?',
                    message: 'Your profile will be hidden from Discover and you won\'t get new matches.\nExisting matches can still chat with you.',
                    confirmButtonText: 'Pause',
                  );
                  
                  if (confirmed) {
                    setState(() {
                      _pauseProfile = true;
                    });
                    _saveProfilePaused(true);
                  }
                  // If cancelled, toggle stays as-is (no state change)
                } else {
                  // CASE 2: Turning OFF Pause Profile
                  final confirmed = await _showConfirmationDialog(
                    title: 'Resume profile?',
                    message: 'Your profile will become visible in Discover again and you can start matching.',
                    confirmButtonText: 'Resume',
                  );
                  
                  if (confirmed) {
                    setState(() {
                      _pauseProfile = false;
                    });
                    _saveProfilePaused(false);
                  }
                  // If cancelled, keep paused (no state change)
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrivacyMessagingSection(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: context.colors.textPrimary.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 20,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 10),
                Text(
                  'Privacy & Messaging',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: context.colors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Control your activity visibility',
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 13,
                color: context.colors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Divider(color: theme.colorScheme.outlineVariant),
            const SizedBox(height: 16),
            // Show online status toggle
            _buildToggleRow(
              theme: theme,
              icon: Icons.circle_outlined,
              title: 'Show Online Status',
              subtitle: 'Let matches see when you\'re active',
              value: _showOnlineStatus,
              onChanged: (value) async {
                if (value) {
                  // Turning ON - no confirmation needed
                  setState(() {
                    _showOnlineStatus = value;
                  });
                  _saveShowOnlineStatus(value);
                } else {
                  // Turning OFF - show confirmation BEFORE changing state
                  final confirmed = await showDialog<bool>(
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
                              AppNavigator.pop(context, false);
                            },
                            child: Text('Cancel'),
                          ),
                          OutlinedButton(
                            onPressed: () {
                              AppNavigator.pop(context, true);
                            },
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: AppColors.primary),
                            ),
                            child: Text('Turn Off'),
                          ),
                        ],
                      ),
                    ) ?? false;
                  
                  if (confirmed) {
                    setState(() {
                      _showOnlineStatus = false;
                    });
                    _saveShowOnlineStatus(false);
                  }
                  // If cancelled, toggle stays as-is (no state change)
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleRow({
    required ThemeData theme,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    return SizedBox(
      height: 64,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: context.colors.primary.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 20,
              color: context.colors.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    color: context.colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Transform.scale(
            scale: 1.05,
            child: Switch(
              value: value,
              onChanged: onChanged,
              activeColor: context.colors.primary,
              inactiveTrackColor: context.colors.border,
            ),
          ),
        ],
      ),
    );
  }
}

