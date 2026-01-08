import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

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

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [
          IconButton(
            onPressed: _isSaving ? null : _save,
            icon: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_rounded),
            tooltip: 'Save',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppUI.r24),
                boxShadow: AppUI.softShadow(Colors.black),
              ),
              child: Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppUI.r24),
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    AspectRatio(
                      aspectRatio: 3 / 4,
                      child: PageView.builder(
                        itemCount: _photos.length,
                        onPageChanged: (i) =>
                            setState(() => _activePhotoIndex = i),
                        itemBuilder: (context, index) {
                          final url = _photos[index];
                          if (url.trim().isEmpty) {
                            return Container(
                              color: theme.colorScheme.surfaceContainerHighest,
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.person_rounded,
                                size: 56,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            );
                          }
                          return Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: theme.colorScheme.surfaceContainerHighest,
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.broken_image_rounded,
                                size: 48,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Profile photos',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: _addPhoto,
                                icon: const Icon(
                                  Icons.add_photo_alternate_outlined,
                                ),
                                tooltip: 'Add photo',
                              ),
                              IconButton(
                                onPressed: _removeActivePhoto,
                                icon: const Icon(Icons.delete_outline_rounded),
                                tooltip: 'Remove photo',
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          _DotsIndicator(
                            count: _photos.length,
                            activeIndex: _activePhotoIndex,
                          ),
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'In Phase‑1, add photos using image URLs.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Basics',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _branchController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Branch'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _yearController,
              decoration: const InputDecoration(labelText: 'Year'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _bioController,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Bio',
                hintText: 'A short intro that feels like you',
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Interests',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _addCustomInterest,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ...kInterestOptions.map(
                  (interest) => FilterChip(
                    selected: _selectedInterests.contains(interest),
                    label: Text(interest),
                    onSelected: (_) => _toggleInterest(interest),
                  ),
                ),
                ..._selectedInterests
                    .where((i) => !kInterestOptions.contains(i))
                    .map(
                      (interest) => InputChip(
                        label: Text(interest),
                        selected: true,
                        onPressed: () => _toggleInterest(interest),
                        onDeleted: () => _toggleInterest(interest),
                      ),
                    ),
              ],
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _isSaving ? null : _save,
              child: _isSaving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save changes'),
            ),
          ],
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
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: i == activeIndex ? 18 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: i == activeIndex
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
  }
}


