import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/data/dummy_data.dart';
import '../../../core/state/user_state.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../models/profile_model.dart';

class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key});

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  late AmityProfile _profile;
  late final TextEditingController _nameController;
  late final TextEditingController _branchController;
  late final TextEditingController _yearController;
  late final TextEditingController _bioController;

  late final Set<String> _selectedInterests;
  late final List<String> _photos;

  int _activePhotoIndex = 0;
  final UserService _userService = UserService();
  final AuthService _authService = AuthService();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _profile = userProfileNotifier.value;
    _nameController = TextEditingController(text: _profile.name);
    _branchController = TextEditingController(text: _profile.branch);
    _yearController = TextEditingController(text: _profile.year);
    _bioController = TextEditingController(text: _profile.bio);
    _selectedInterests = {..._profile.interests};
    _photos = [..._profile.photos.where((p) => p.trim().isNotEmpty)];
    if (_photos.isEmpty) _photos.add('');
    
    // Listen to profile changes from Firestore stream
    // This ensures UI updates when profile changes (e.g., from another device)
    userProfileNotifier.addListener(_onProfileChanged);
  }

  /// Called when userProfileNotifier value changes (from Firestore stream)
  void _onProfileChanged() {
    if (!mounted) return;
    
    final updatedProfile = userProfileNotifier.value;
    
    // Only update if profile actually changed to avoid unnecessary rebuilds
    if (updatedProfile.id != _profile.id || 
        updatedProfile.name != _profile.name ||
        updatedProfile.branch != _profile.branch ||
        updatedProfile.year != _profile.year ||
        updatedProfile.bio != _profile.bio ||
        updatedProfile.primaryPhotoUrl != _profile.primaryPhotoUrl ||
        updatedProfile.interests.length != _profile.interests.length ||
        !updatedProfile.interests.every((i) => _profile.interests.contains(i))) {
      
      setState(() {
        _profile = updatedProfile;
        // Update controllers only if user hasn't made local edits
        // This prevents overwriting user's in-progress edits
        if (_nameController.text == _profile.name || _nameController.text.isEmpty) {
          _nameController.text = updatedProfile.name;
        }
        if (_branchController.text == _profile.branch || _branchController.text.isEmpty) {
          _branchController.text = updatedProfile.branch;
        }
        if (_yearController.text == _profile.year || _yearController.text.isEmpty) {
          _yearController.text = updatedProfile.year;
        }
        if (_bioController.text == _profile.bio || _bioController.text.isEmpty) {
          _bioController.text = updatedProfile.bio;
        }
        
        // Update photos and interests from Firestore
        final newPhotos = [...updatedProfile.photos.where((p) => p.trim().isNotEmpty)];
        if (newPhotos.isNotEmpty) {
          _photos.clear();
          _photos.addAll(newPhotos);
          if (_photos.isEmpty) _photos.add('');
          _activePhotoIndex = _activePhotoIndex.clamp(0, _photos.length - 1);
        }
        
        _selectedInterests.clear();
        _selectedInterests.addAll(updatedProfile.interests);
      });
    }
  }

  @override
  void dispose() {
    userProfileNotifier.removeListener(_onProfileChanged);
    _nameController.dispose();
    _branchController.dispose();
    _yearController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    final controller = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add photo URL'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Photo URL',
              hintText: 'Paste an image link',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(controller.text.trim()),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    final trimmed = (url ?? '').trim();
    if (trimmed.isEmpty) return;
    setState(() {
      if (_photos.length == 1 && _photos.first.trim().isEmpty) {
        _photos[0] = trimmed;
      } else {
        _photos.add(trimmed);
      }
      _activePhotoIndex = (_photos.length - 1).clamp(0, _photos.length - 1);
    });
  }

  void _removeActivePhoto() {
    if (_photos.isEmpty) return;
    setState(() {
      _photos.removeAt(_activePhotoIndex.clamp(0, _photos.length - 1));
      if (_photos.isEmpty) _photos.add('');
      _activePhotoIndex = _activePhotoIndex.clamp(0, _photos.length - 1);
    });
  }

  void _toggleInterest(String interest) {
    setState(() {
      if (_selectedInterests.contains(interest)) {
        _selectedInterests.remove(interest);
      } else {
        _selectedInterests.add(interest);
      }
    });
  }

  Future<void> _addCustomInterest() async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add interest'),
          content: TextField(
            controller: controller,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Interest',
              hintText: 'e.g. Badminton',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(controller.text.trim()),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return;
    setState(() => _selectedInterests.add(trimmed));
  }

  void _navigateToAccountSettings() {
    Navigator.of(context).pushNamed(AppRoutes.accountSettings);
  }

  void _navigateToPrivacyVisibility() {
    Navigator.of(context).pushNamed(AppRoutes.privacyVisibility);
  }

  Future<void> _handleLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppUI.r20),
          ),
          title: Text(
            'Logout',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Text(
            'Are you sure you want to logout?',
            style: theme.textTheme.bodyMedium,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'Cancel',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: theme.colorScheme.error,
                foregroundColor: theme.colorScheme.onError,
              ),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      try {
        // Stop profile stream listener before signing out
        stopProfileStreamListener();
        await _authService.signOut();
        if (mounted) {
          Navigator.of(context).pushNamedAndRemoveUntil(
            AppRoutes.welcome,
            (route) => false,
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error logging out: ${e.toString()}'),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final user = _authService.currentUser;
      if (user == null) {
        throw Exception('No authenticated user');
      }

      final cleanedPhotos =
          _photos.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      final name = _nameController.text.trim().isEmpty 
          ? 'You' 
          : _nameController.text.trim();
      final branch = _branchController.text.trim().isEmpty
          ? _profile.branch
          : _branchController.text.trim();
      final year = _yearController.text.trim().isEmpty 
          ? _profile.year 
          : _yearController.text.trim();
      final bio = _bioController.text.trim().isEmpty 
          ? _profile.bio 
          : _bioController.text.trim();
      final interests = _selectedInterests.toList()..sort();

      // Get existing user data to fill missing fields
      final existingUserData = await _userService.getCurrentUserData();
      final gender = currentGender.isNotEmpty ? currentGender : (existingUserData?['gender']?.toString() ?? 'female');
      final interestedIn = existingUserData?['interestedIn']?.toString() ?? 
          (gender.toLowerCase() == 'female' ? 'male' : 'female');
      final campus = existingUserData?['campus']?.toString() ?? '';
      final email = user.email ?? existingUserData?['email']?.toString() ?? '';
      final phone = user.phoneNumber ?? existingUserData?['phone']?.toString() ?? '';
      final photoUrl = cleanedPhotos.isNotEmpty ? cleanedPhotos.first : 
          (existingUserData?['photoUrl']?.toString() ?? 
           existingUserData?['profilePhotoUrl']?.toString() ?? '');

      // Save complete profile using saveUserProfile method
      await _userService.saveUserProfile(
        uid: FirebaseAuth.instance.currentUser!.uid,
        name: name,
        email: email,
        phone: phone,
        gender: gender,
        interestedIn: interestedIn,
        campus: campus,
        course: branch, // Map branch to course
        year: year,
        bio: bio,
        interests: interests,
        photoUrl: photoUrl,
      );

      // Update photos separately if needed
      if (cleanedPhotos.isNotEmpty) {
        await _userService.updateProfilePhotos(cleanedPhotos);
      }

      // Update local state
      final updated = _profile.copyWith(
        name: name,
        branch: branch,
        year: year,
        bio: bio,
        photoUrls: cleanedPhotos,
        imageUrl: cleanedPhotos.isNotEmpty ? cleanedPhotos.first : _profile.imageUrl,
        interests: interests,
        isSelf: true,
      );

      updateUserProfile(updated);

      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving profile: ${e.toString()}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mediaQuery = MediaQuery.of(context);
    final bottomPadding = mediaQuery.padding.bottom;
    final keyboardHeight = mediaQuery.viewInsets.bottom;

    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: theme.colorScheme.background,
        title: Text(
          'My Profile',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(
                  left: AppUI.md,
                  right: AppUI.md,
                  top: AppUI.sm,
                  bottom: keyboardHeight > 0 ? AppUI.md : AppUI.xl + 80,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildProfileHeader(context, theme),
                    SizedBox(height: AppUI.lg),
                    _buildBasicInfoCard(context, theme),
                    SizedBox(height: AppUI.md),
                    _buildBioCard(context, theme),
                    SizedBox(height: AppUI.lg),
                    _buildInterestsSection(context, theme),
                    SizedBox(height: AppUI.xl),
                    _buildAccountControlsSection(context, theme),
                    SizedBox(height: AppUI.lg),
                  ],
                ),
              ),
            ),
            _buildStickySaveButton(context, theme, bottomPadding),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader(BuildContext context, ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppUI.r24),
        boxShadow: AppUI.softShadow(Colors.black),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppUI.r24),
        child: Stack(
          children: [
            AspectRatio(
              aspectRatio: 3 / 4,
              child: Stack(
                children: [
                  PageView.builder(
                    itemCount: _photos.length,
                    onPageChanged: (i) => setState(() => _activePhotoIndex = i),
                    itemBuilder: (context, index) {
                      final url = _photos[index];
                      if (url.trim().isEmpty) {
                        return Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                theme.colorScheme.surfaceContainerHighest,
                                theme.colorScheme.surfaceContainerHighest.withOpacity(0.7),
                              ],
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.person_rounded,
                            size: 64,
                            color: theme.colorScheme.onSurfaceVariant.withOpacity(0.5),
                          ),
                        );
                      }
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    theme.colorScheme.surfaceContainerHighest,
                                    theme.colorScheme.surfaceContainerHighest.withOpacity(0.7),
                                  ],
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.broken_image_rounded,
                                size: 48,
                                color: theme.colorScheme.onSurfaceVariant.withOpacity(0.5),
                              ),
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withOpacity(0.0),
                                  Colors.black.withOpacity(0.15),
                                ],
                                stops: const [0.6, 1.0],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  Positioned(
                    bottom: AppUI.md,
                    left: 0,
                    right: 0,
                    child: _DotsIndicator(
                      count: _photos.length,
                      activeIndex: _activePhotoIndex,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: AppUI.md,
              right: AppUI.md,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildFloatingButton(
                    context: context,
                    theme: theme,
                    icon: Icons.add_photo_alternate_rounded,
                    onTap: _addPhoto,
                    backgroundColor: theme.colorScheme.surface.withOpacity(0.95),
                    iconColor: theme.colorScheme.onSurface,
                  ),
                  SizedBox(width: AppUI.sm),
                  if (_photos.isNotEmpty &&
                      _photos[_activePhotoIndex.clamp(0, _photos.length - 1)].trim().isNotEmpty)
                    _buildFloatingButton(
                      context: context,
                      theme: theme,
                      icon: Icons.delete_outline_rounded,
                      onTap: _removeActivePhoto,
                      backgroundColor: theme.colorScheme.errorContainer.withOpacity(0.95),
                      iconColor: theme.colorScheme.onErrorContainer,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingButton({
    required BuildContext context,
    required ThemeData theme,
    required IconData icon,
    required VoidCallback onTap,
    required Color backgroundColor,
    required Color iconColor,
  }) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(AppUI.r20),
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppUI.r20),
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          child: Icon(icon, size: 24, color: iconColor),
        ),
      ),
    );
  }

  Widget _buildBasicInfoCard(BuildContext context, ThemeData theme) {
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
            Text(
              'Basic Info',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            ),
            SizedBox(height: AppUI.md),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              style: theme.textTheme.bodyLarge,
              decoration: InputDecoration(
                labelText: 'Name',
                labelStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest.withOpacity(0.4),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppUI.r12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: AppUI.md,
                  vertical: AppUI.md,
                ),
              ),
            ),
            SizedBox(height: AppUI.sm),
            TextField(
              controller: _branchController,
              textCapitalization: TextCapitalization.words,
              style: theme.textTheme.bodyLarge,
              decoration: InputDecoration(
                labelText: 'Branch',
                labelStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest.withOpacity(0.4),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppUI.r12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: AppUI.md,
                  vertical: AppUI.md,
                ),
              ),
            ),
            SizedBox(height: AppUI.sm),
            TextField(
              controller: _yearController,
              style: theme.textTheme.bodyLarge,
              decoration: InputDecoration(
                labelText: 'Year',
                labelStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest.withOpacity(0.4),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppUI.r12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: AppUI.md,
                  vertical: AppUI.md,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBioCard(BuildContext context, ThemeData theme) {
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
            Text(
              'About Me',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            ),
            SizedBox(height: AppUI.md),
            TextField(
              controller: _bioController,
              minLines: 4,
              maxLines: 6,
              style: theme.textTheme.bodyLarge,
              decoration: InputDecoration(
                labelText: 'Bio',
                hintText: 'Share a bit about yourself...',
                hintStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant.withOpacity(0.6),
                ),
                labelStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest.withOpacity(0.4),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppUI.r12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: EdgeInsets.all(AppUI.md),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInterestsSection(BuildContext context, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Interests',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _addCustomInterest,
              icon: Icon(
                Icons.add_rounded,
                size: 20,
                color: theme.colorScheme.primary,
              ),
              label: Text(
                'Add',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                padding: EdgeInsets.symmetric(
                  horizontal: AppUI.sm,
                  vertical: AppUI.xs,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: AppUI.md),
        Wrap(
          spacing: AppUI.sm,
          runSpacing: AppUI.sm,
          children: [
            ...kInterestOptions.map(
              (interest) => FilterChip(
                selected: _selectedInterests.contains(interest),
                label: Text(
                  interest,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: _selectedInterests.contains(interest)
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                ),
                onSelected: (_) => _toggleInterest(interest),
                padding: EdgeInsets.symmetric(
                  horizontal: AppUI.sm,
                  vertical: AppUI.xs,
                ),
                selectedColor: theme.colorScheme.primaryContainer,
                checkmarkColor: theme.colorScheme.onPrimaryContainer,
                side: BorderSide(
                  color: _selectedInterests.contains(interest)
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant.withOpacity(0.5),
                  width: 1,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppUI.r20),
                ),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            ..._selectedInterests
                .where((i) => !kInterestOptions.contains(i))
                .map(
                  (interest) => InputChip(
                    label: Text(
                      interest,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    selected: true,
                    onPressed: () => _toggleInterest(interest),
                    onDeleted: () => _toggleInterest(interest),
                    deleteIcon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: AppUI.sm,
                      vertical: AppUI.xs,
                    ),
                    backgroundColor: theme.colorScheme.primaryContainer,
                    selectedColor: theme.colorScheme.primaryContainer,
                    side: BorderSide(
                      color: theme.colorScheme.primary,
                      width: 1,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppUI.r20),
                    ),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
          ],
        ),
      ],
    );
  }

  Widget _buildAccountControlsSection(BuildContext context, ThemeData theme) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppUI.r20),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          _buildAccountControlRow(
            context: context,
            theme: theme,
            icon: Icons.settings_rounded,
            title: 'Account Settings',
            onTap: _navigateToAccountSettings,
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: theme.colorScheme.outlineVariant.withOpacity(0.3),
          ),
          _buildAccountControlRow(
            context: context,
            theme: theme,
            icon: Icons.visibility_rounded,
            title: 'Privacy & Visibility',
            onTap: _navigateToPrivacyVisibility,
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: theme.colorScheme.outlineVariant.withOpacity(0.3),
          ),
          _buildAccountControlRow(
            context: context,
            theme: theme,
            icon: Icons.logout_rounded,
            title: 'Logout',
            onTap: _handleLogout,
            isDestructive: false,
          ),
          
        ],
      ),
    );
  }

  Widget _buildAccountControlRow({
    required BuildContext context,
    required ThemeData theme,
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    final color = isDestructive
        ? theme.colorScheme.error
        : theme.colorScheme.onSurface;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: AppUI.md,
          vertical: AppUI.md,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: color.withOpacity(0.8),
            ),
            SizedBox(width: AppUI.md),
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: color,
                  fontWeight: isDestructive ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant.withOpacity(0.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStickySaveButton(
    BuildContext context,
    ThemeData theme,
    double bottomPadding,
  ) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        AppUI.md,
        AppUI.sm,
        AppUI.md,
        bottomPadding + AppUI.md,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: FilledButton(
          onPressed: _isSaving ? null : _save,
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 56),
            padding: EdgeInsets.symmetric(vertical: AppUI.md),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppUI.r16),
            ),
            elevation: 0,
          ),
          child: _isSaving
              ? SizedBox(
                  height: 24,
                  width: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      theme.colorScheme.onPrimary,
                    ),
                  ),
                )
              : Text(
                  'Save Changes',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                    color: theme.colorScheme.onPrimary,
                  ),
                ),
        ),
      ),
    );
  }
}

class _DotsIndicator extends StatelessWidget {
  const _DotsIndicator({required this.count, required this.activeIndex});

  final int count;
  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (count <= 1) return const SizedBox.shrink();

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(
        count,
        (i) => AnimatedContainer(
          duration: AppUI.med,
          curve: AppUI.curve,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: i == activeIndex ? 24 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: i == activeIndex
                ? theme.colorScheme.surface
                : theme.colorScheme.surface.withOpacity(0.4),
            borderRadius: BorderRadius.circular(999),
            boxShadow: i == activeIndex
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.15),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
        ),
      ),
    );
  }
}


