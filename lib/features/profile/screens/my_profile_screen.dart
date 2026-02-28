import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/data/dummy_data.dart';
import '../../../core/state/user_state.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/amor_loader.dart';
import '../../../shared/widgets/profile_music_card.dart';
import '../../../features/music/screens/music_picker_screen.dart';
import '../models/profile_model.dart';

class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key});

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> with TickerProviderStateMixin {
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

  late AnimationController _entranceController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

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
    
    // Subtle entrance animations
    _entranceController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: Curves.easeOut,
      ),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.02),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _entranceController, curve: Curves.easeOut),
    );
    _entranceController.forward();
    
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
        !updatedProfile.interests.every((i) => _profile.interests.contains(i)) ||
        updatedProfile.music?.trackId != _profile.music?.trackId ||
        updatedProfile.music?.startMs != _profile.music?.startMs) {
      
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
    _entranceController.dispose();
    userProfileNotifier.removeListener(_onProfileChanged);
    _nameController.dispose();
    _branchController.dispose();
    _yearController.dispose();
    _bioController.dispose();
    super.dispose();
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
      backgroundColor: const Color(0xFFFFF9F9),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFFFFF9F9),
        centerTitle: true,
        toolbarHeight: 76,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          color: theme.colorScheme.onSurface,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'My Profile',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 21,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Your identity in AMOR',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 20),
            child: IconButton(
              icon: Icon(
                Icons.settings_rounded,
                color: theme.colorScheme.onSurface,
              ),
              onPressed: () {
                Navigator.of(context).pushNamed(AppRoutes.settings);
              },
            ),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: Column(
              children: [
                Expanded(
                    child: SingleChildScrollView(
                    padding: EdgeInsets.only(
                      left: 20,
                      right: 20,
                      top: 0,
                      bottom: keyboardHeight > 0 ? 16 : 140,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildProfileHeader(context, theme),
                        _buildBasicInfoCard(context, theme),
                        _buildBioCard(context, theme),
                        _buildMusicSection(context, theme),
                        _buildInterestsSection(context, theme),
                      ],
                    ),
                  ),
                ),
                _buildStickySaveButton(context, theme, bottomPadding),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader(BuildContext context, ThemeData theme) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 15 * (1 - value)),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.12),
              blurRadius: 25,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Stack(
            children: [
              InkWell(
                onTap: () {
                  Navigator.of(context).pushNamed(AppRoutes.profilePreview);
                },
                borderRadius: BorderRadius.circular(26),
                child: AspectRatio(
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
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.center,
                                    colors: [
                                      Colors.black.withOpacity(0.18),
                                      Colors.transparent,
                                    ],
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
              ),
            ],
          ),
        ),
      ),
    );
  }


  Widget _buildBasicInfoCard(BuildContext context, ThemeData theme) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 15 * (1 - value)),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(top: 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Basic Info',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 18,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontSize: 15,
                ),
                decoration: InputDecoration(
                  labelText: 'Name',
                  labelStyle: theme.textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF8E8E93),
                    fontSize: 13,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFFFF7F8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: Color(0xFFE88FA3),
                      width: 1.2,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 18,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _branchController,
                textCapitalization: TextCapitalization.words,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontSize: 15,
                ),
                decoration: InputDecoration(
                  labelText: 'Branch',
                  labelStyle: theme.textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF8E8E93),
                    fontSize: 13,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFFFF7F8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: Color(0xFFE88FA3),
                      width: 1.2,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 18,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _yearController,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontSize: 15,
                ),
                decoration: InputDecoration(
                  labelText: 'Year',
                  labelStyle: theme.textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF8E8E93),
                    fontSize: 13,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFFFF7F8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: Color(0xFFE88FA3),
                      width: 1.2,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 18,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBioCard(BuildContext context, ThemeData theme) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 15 * (1 - value)),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(top: 22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'About Me',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 18,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _bioController,
                minLines: 4,
                maxLines: 6,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontSize: 15,
                ),
                decoration: InputDecoration(
                  labelText: 'Bio',
                  hintText: 'Share a bit about yourself...',
                  hintStyle: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant.withOpacity(0.6),
                  ),
                  labelStyle: theme.textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF8E8E93),
                    fontSize: 13,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFFFF7F8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: Color(0xFFE88FA3),
                      width: 1.2,
                    ),
                  ),
                  contentPadding: const EdgeInsets.all(18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMusicSection(BuildContext context, ThemeData theme) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 15 * (1 - value)),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(top: 22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Profile Music',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 18,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 16),
              ProfileMusicCard(
                music: _profile.music,
                onChooseSong: _handleChooseMusic,
                onChangeSong: _handleChooseMusic,
                onRemoveSong: _profile.music != null ? _handleRemoveMusic : null,
                onPreview: _handlePreviewMusic,
                showPreviewButton: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleChooseMusic() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (context) => const MusicPickerScreen(),
      ),
    );

    if (result != null && mounted) {
      // Music is already saved by MusicTrimScreen
      // Just reload profile to get updated music
      await _reloadProfile();
    }
  }

  Future<void> _handleRemoveMusic() async {
    try {
      final user = _authService.currentUser;
      if (user == null) return;

      // Remove music from Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({
        'music': FieldValue.delete(),
        'profileMusic': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Reload profile
      await _reloadProfile();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error removing music: ${e.toString()}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  void _handlePreviewMusic() {
    // Preview is handled by ProfileMusicCard
  }

  Future<void> _reloadProfile() async {
    try {
      // Reload profile from Firestore stream (userProfileNotifier)
      // The stream will automatically update _profile via _onProfileChanged
      final userData = await _userService.getCurrentUserData();
      if (userData != null && mounted) {
        // Trigger a refresh by updating userProfileNotifier
        // The stream listener will handle the update
        final updatedProfile = userProfileNotifier.value;
        if (updatedProfile.id == _profile.id) {
          setState(() {
            _profile = updatedProfile;
          });
        }
      }
    } catch (e) {
      // Silent error handling
    }
  }

  Widget _buildInterestsSection(BuildContext context, ThemeData theme) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 15 * (1 - value)),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(top: 22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Interests',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 18,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _addCustomInterest,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  child: Text(
                    '+ Add',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFFE88FA3),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 10,
              runSpacing: 14,
              children: [
                ...kInterestOptions.map(
                  (interest) {
                    final isSelected = _selectedInterests.contains(interest);
                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _toggleInterest(interest),
                        borderRadius: BorderRadius.circular(30),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            gradient: isSelected
                                ? const LinearGradient(
                                    colors: [Color(0xFFF6C1CC), Color(0xFFE88FA3)],
                                  )
                                : null,
                            color: isSelected ? null : Colors.white,
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: isSelected
                                  ? Colors.transparent
                                  : Colors.grey.withOpacity(0.3),
                              width: 1,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: const Color(0xFFE88FA3).withOpacity(0.25),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isSelected)
                                const Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: Colors.white,
                                ),
                              if (isSelected) const SizedBox(width: 6),
                              Text(
                                interest,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                  color: isSelected
                                      ? Colors.white
                                      : const Color(0xFF444444),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
                ..._selectedInterests
                    .where((i) => !kInterestOptions.contains(i))
                    .map(
                      (interest) => Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _toggleInterest(interest),
                          borderRadius: BorderRadius.circular(30),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFF6C1CC), Color(0xFFE88FA3)],
                              ),
                              borderRadius: BorderRadius.circular(30),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFE88FA3).withOpacity(0.25),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  interest,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
              ],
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
    return _SaveButton(
      isSaving: _isSaving,
      onTap: _save,
    );
  }
}

class _SaveButton extends StatefulWidget {
  const _SaveButton({
    required this.isSaving,
    required this.onTap,
  });

  final bool isSaving;
  final VoidCallback onTap;

  @override
  State<_SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends State<_SaveButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.97).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOut,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    _controller.forward();
  }

  void _handleTapUp(TapUpDetails details) {
    _controller.reverse();
    if (!widget.isSaving) {
      widget.onTap();
    }
  }

  void _handleTapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: GestureDetector(
            onTapDown: _handleTapDown,
            onTapUp: _handleTapUp,
            onTapCancel: _handleTapCancel,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 60,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFF6C1CC), Color(0xFFE88FA3)],
                ),
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFE88FA3).withOpacity(0.25),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Center(
                child: widget.isSaving
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: AmorLoader(
                          size: 20,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Save Changes',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                          color: Colors.white,
                        ),
                      ),
              ),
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


