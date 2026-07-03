import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/data/dummy_data.dart';
import '../../../core/navigation/app_transitions.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/state/user_state.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/services/storage_service.dart';
import '../../../shared/widgets/amor_loader.dart';
import '../../../shared/widgets/card.dart';
import '../../../shared/widgets/profile_music_card.dart';
import '../../../features/music/screens/music_picker_screen.dart';
import '../models/profile_model.dart';

// ─────────────────────────────────────────────
// Design Tokens
// ─────────────────────────────────────────────
const _kPink = Color(0xFFE88FA3);
const _kPinkLight = Color(0xFFF6C1CC);
const _kPinkSoft = Color(0xFFFFF0F3);
const _kLavender = Color(0xFFEFEAFF);
const _kLavenderAccent = Color(0xFFB39DDB);

const _kCardRadius = 28.0;
const _kFieldRadius = 18.0;
const _kChipRadius = 32.0;

// ─────────────────────────────────────────────
// Main Screen
// ─────────────────────────────────────────────

class MyProfilePreviewScreen extends StatefulWidget {
  const MyProfilePreviewScreen({super.key});

  @override
  State<MyProfilePreviewScreen> createState() => _MyProfilePreviewScreenState();
}

class _MyProfilePreviewScreenState extends State<MyProfilePreviewScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;

  // ── Profile State ──────────────────────────
  late AmityProfile _profile;
  late AmityProfile _originalProfile;
  late final TextEditingController _nameController;
  late final TextEditingController _branchController;
  late final TextEditingController _yearController;
  late final TextEditingController _bioController;
  late final Set<String> _selectedInterests;

  // ── Photo State ───────────────────────────
  List<String> _photos = [];
  bool _isUploading = false;
  int? _draggedIndex;

  // ── Services ──────────────────────────────
  final UserService _userService = UserService();
  final AuthService _authService = AuthService();
  final StorageService _storageService = StorageService();

  // ── Save State ────────────────────────────
  bool _isSaving = false;

  // ── Animation Controllers ─────────────────
  late AnimationController _shimmerCtrl;
  late Animation<double> _shimmerAnim;

  // ── Has Changes ───────────────────────────
  bool get _hasChanges {
    final cleanedPhotos =
        _photos.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final originalPhotos =
        _originalProfile.photos.where((p) => p.trim().isNotEmpty).toList();
    final sortedSelected = _selectedInterests.toList()..sort();
    final sortedOriginal = _originalProfile.interests.toList()..sort();
    return _nameController.text.trim() != _originalProfile.name ||
        _branchController.text.trim() != _originalProfile.branch ||
        _yearController.text.trim() != _originalProfile.year ||
        _bioController.text.trim() != _originalProfile.bio ||
        cleanedPhotos.join(',') != originalPhotos.join(',') ||
        sortedSelected.join(',') != sortedOriginal.join(',');
  }

  // ─────────────────────────────────────────────
  // LIFECYCLE
  // ─────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this, initialIndex: 0);

    _profile = userProfileNotifier.value;
    _originalProfile = _profile;

    _nameController = TextEditingController(text: _profile.name);
    _branchController = TextEditingController(text: _profile.branch);
    _yearController = TextEditingController(text: _profile.year);
    _bioController = TextEditingController(text: _profile.bio);
    _selectedInterests = {..._profile.interests};

    _photos = [..._profile.validPhotos];
    while (_photos.length < 6) {
      _photos.add('');
    }
    _photos = _photos.take(6).toList();

    _shimmerCtrl = AnimationController(
      duration: const Duration(milliseconds: 1600),
      vsync: this,
    )..repeat();
    _shimmerAnim = Tween(begin: -1.5, end: 2.5).animate(
      CurvedAnimation(parent: _shimmerCtrl, curve: Curves.easeInOut),
    );

    userProfileNotifier.addListener(_onProfileChanged);
  }

  void _onProfileChanged() {
    if (!mounted) return;
    final updatedProfile = userProfileNotifier.value;
    if (updatedProfile.id == _profile.id) {
      final currentPhotos = _profile.validPhotos;
      final newPhotos = updatedProfile.validPhotos;
      final photosChanged = newPhotos.length != currentPhotos.length ||
          !newPhotos.every((p) => currentPhotos.contains(p)) ||
          !currentPhotos.every((p) => newPhotos.contains(p));

      setState(() {
        _profile = updatedProfile;
        _nameController.text = updatedProfile.name;
        _branchController.text = updatedProfile.branch;
        _yearController.text = updatedProfile.year;
        _bioController.text = updatedProfile.bio;

        _selectedInterests.clear();
        _selectedInterests.addAll(updatedProfile.interests);

        if (photosChanged) {
          final photoList = [...updatedProfile.validPhotos];
          while (photoList.length < 6) {
            photoList.add('');
          }
          _photos = photoList.take(6).toList();
        }
      });
    }
  }

  @override
  void dispose() {
    userProfileNotifier.removeListener(_onProfileChanged);
    _tabController.dispose();
    _nameController.dispose();
    _branchController.dispose();
    _yearController.dispose();
    _bioController.dispose();
    _shimmerCtrl.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────
  // PHOTO MANAGEMENT
  // ─────────────────────────────────────────────

  Future<void> _addPhoto(int index) async {
    if (_isUploading) return;

    try {
      final file = await _storageService.pickImageFromGallery();
      if (file == null || !mounted) return;

      setState(() => _isUploading = true);

      final user = _authService.currentUser;
      if (user == null) throw Exception('No authenticated user');

      final url = await _storageService.uploadUserPhoto(
        file,
        user.uid,
      );

      if (mounted) {
        setState(() {
          _photos[index] = url;
          _isUploading = false;
        });
        await _savePhotos();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to add photo: ${e.toString()}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Future<void> _removePhoto(int index) async {
    if (_photos[index].isEmpty) return;

    final urlToDelete = _photos[index];

    setState(() {
      _photos[index] = '';
      final nonEmpty = _photos.where((p) => p.isNotEmpty).toList();
      _photos = [...nonEmpty];
      while (_photos.length < 6) {
        _photos.add('');
      }
    });

    try {
      await _storageService.deleteImage(urlToDelete);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete photo from storage: ${e.toString()}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
      return;
    }

    await _savePhotos();
  }

  void _reorderPhotos(int oldIndex, int newIndex) {
    if (oldIndex == newIndex) return;

    setState(() {
      final item = _photos.removeAt(oldIndex);
      _photos.insert(newIndex, item);
    });
    _savePhotos();
  }

  Future<void> _savePhotos() async {
    try {
      final cleanedPhotos =
          _photos.where((p) => p.trim().isNotEmpty).toList();

      await _userService.updateProfilePhotos(cleanedPhotos);

      final updated = _profile.copyWith(
        photoUrls: cleanedPhotos,
        imageUrl: cleanedPhotos.isNotEmpty ? cleanedPhotos.first : '',
      );
      updateUserProfile(updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save photos: ${e.toString()}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  // ─────────────────────────────────────────────
  // INTERESTS
  // ─────────────────────────────────────────────

  void _toggleInterest(String interest) {
    HapticFeedback.selectionClick();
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
          backgroundColor: context.colors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            'Add Interest',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: context.colors.textPrimary,
              fontSize: 18,
            ),
          ),
          content: TextField(
            controller: controller,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Interest',
              hintText: 'e.g. Badminton',
              filled: true,
              fillColor: context.colors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(_kFieldRadius),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(_kFieldRadius),
                borderSide: const BorderSide(color: _kPink, width: 1.5),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => AppNavigator.pop(context),
              child: Text(
                'Cancel',
                style: TextStyle(color: context.colors.textSecondary),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _kPink,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () =>
                  AppNavigator.pop(context, controller.text.trim()),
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

  // ─────────────────────────────────────────────
  // MUSIC
  // ─────────────────────────────────────────────

  Future<void> _handleChooseMusic() async {
    final result = await AppNavigator.pushRoute<Map<String, dynamic>>(
      context,
      AppTransitions.fadeSlide(const MusicPickerScreen()),
    );
    if (result != null && mounted) {
      await _reloadProfile();
    }
  }

  Future<void> _handleRemoveMusic() async {
    try {
      final user = _authService.currentUser;
      if (user == null) return;
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({
        'music': FieldValue.delete(),
        'profileMusic': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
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

  void _handlePreviewMusic() {}

  Future<void> _reloadProfile() async {
    try {
      final userData = await _userService.getCurrentUserData();
      if (userData != null && mounted) {
        final updatedProfile = userProfileNotifier.value;
        if (updatedProfile.id == _profile.id) {
          setState(() {
            _profile = updatedProfile;
            _originalProfile = updatedProfile;
          });
        }
      }
    } catch (_) {}
  }

  // ─────────────────────────────────────────────
  // SAVE
  // ─────────────────────────────────────────────

  Future<void> _save() async {
    if (_isSaving || !_hasChanges) return;
    HapticFeedback.mediumImpact();
    setState(() => _isSaving = true);

    try {
      final user = _authService.currentUser;
      if (user == null) throw Exception('No authenticated user');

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

      await _userService.updateProfile(
        name: name,
        branch: branch,
        year: year,
        bio: bio,
        interests: interests,
      );

      if (cleanedPhotos.isNotEmpty) {
        await _userService.updateProfilePhotos(cleanedPhotos);
      }

      final updated = _profile.copyWith(
        name: name,
        branch: branch,
        year: year,
        bio: bio,
        photoUrls: cleanedPhotos,
        imageUrl:
            cleanedPhotos.isNotEmpty ? cleanedPhotos.first : _profile.imageUrl,
        interests: interests,
        isSelf: true,
      );
      updateUserProfile(updated);

      setState(() {
        _originalProfile = updated;
        _isSaving = false;
      });

      HapticFeedback.heavyImpact();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Profile saved!'),
            backgroundColor: _kPink,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving profile: ${e.toString()}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  // ─────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final appBarIconColor = isDark ? Colors.white : AppColors.textPrimary;
    final appBarTitleColor =
        isDark ? Colors.white.withOpacity(0.95) : AppColors.textPrimary;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: appBarIconColor,
          ),
          onPressed: () => AppNavigator.pop(context),
        ),
        title: Text(
          'Profile Preview',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: appBarTitleColor,
            letterSpacing: -0.3,
          ),
        ),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: theme.colorScheme.primary,
          indicatorWeight: 2,
          indicatorSize: TabBarIndicatorSize.label,
          labelColor: theme.colorScheme.primary,
          unselectedLabelColor:
              theme.colorScheme.onSurface.withOpacity(0.5),
          tabs: const [
            Tab(text: 'Your Profile'),
            Tab(text: 'Edit Profile'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        physics: const BouncingScrollPhysics(),
        children: [
          _buildProfileView(),
          _buildEditProfile(theme),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // YOUR PROFILE TAB
  // ─────────────────────────────────────────────

  Widget _buildProfileView() {
    return PremiumProfileCard(
      profile: _profile,
    );
  }

  // ─────────────────────────────────────────────
  // EDIT PROFILE TAB
  // ─────────────────────────────────────────────

  Widget _buildEditProfile(ThemeData theme) {
    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 140),
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildPhotoGrid(theme),
              const SizedBox(height: 20),
              _buildAboutMeSection(),
              const SizedBox(height: 14),
              _buildInterestsSection(),
              const SizedBox(height: 14),
              _buildPromptsSection(),
              const SizedBox(height: 14),
              _buildMusicSection(),
              const SizedBox(height: 14),
              _buildBasicInfoSection(),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _buildStickySaveButton(),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────
  // PHOTO GRID
  // ─────────────────────────────────────────────

  Widget _buildPhotoGrid(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_kPinkLight, _kPink],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.photo_library_rounded,
                    color: Colors.white, size: 16),
              ),
              const SizedBox(width: 10),
              Text(
                'Photos',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: context.colors.textPrimary,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
        ),
        Text(
          'Add up to 6 photos. First photo is your main profile photo.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.75,
          ),
          itemCount: 6,
          itemBuilder: (context, index) => _buildPhotoSlot(theme, index),
        ),
      ],
    );
  }

  Widget _buildPhotoSlot(ThemeData theme, int index) {
    final hasPhoto = _photos[index].isNotEmpty;
    final isDark = theme.brightness == Brightness.dark;
    final emptySlotBackground =
        isDark ? const Color(0xFF1B1B2F) : AppColors.surfaceVariant;
    final emptySlotBorder = isDark
        ? Colors.white.withOpacity(0.10)
        : theme.colorScheme.outlineVariant.withOpacity(0.3);
    final emptySlotIconColor =
        isDark ? Colors.white54 : AppColors.textSecondary;
    final emptySlotTextColor = isDark ? Colors.white60 : AppColors.textSecondary;

    return LongPressDraggable<int>(
      data: index,
      onDragStarted: () {
        setState(() => _draggedIndex = index);
        HapticFeedback.mediumImpact();
      },
      onDragEnd: (_) {
        setState(() => _draggedIndex = null);
      },
      feedback: Material(
        elevation: 8,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          width: 100,
          height: 133,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            image: hasPhoto
                ? DecorationImage(
                    image: NetworkImage(_photos[index]),
                    fit: BoxFit.cover,
                  )
                : null,
            color: hasPhoto ? null : emptySlotBackground,
          ),
          child: hasPhoto
              ? null
              : Icon(
                  Icons.add_photo_alternate_rounded,
                  size: 32,
                  color: emptySlotIconColor,
                ),
        ),
      ),
      child: DragTarget<int>(
        onAccept: (draggedIndex) {
          if (draggedIndex != index) {
            _reorderPhotos(draggedIndex, index);
            HapticFeedback.selectionClick();
          }
        },
        builder: (context, candidateData, rejectedData) {
          final isDraggingOver = candidateData.isNotEmpty;
          final isDragged = _draggedIndex == index;

          return GestureDetector(
            onTap: hasPhoto ? null : () => _addPhoto(index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: isDraggingOver
                      ? AppThemeKit.rosePink
                      : hasPhoto
                          ? theme.colorScheme.outlineVariant.withOpacity(0.3)
                          : emptySlotBorder,
                  width: isDraggingOver ? 2 : 1,
                ),
                boxShadow: isDragged
                    ? [
                        BoxShadow(
                          color: AppThemeKit.rosePink.withOpacity(0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 18,
                          offset: const Offset(0, 2),
                        ),
                      ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (hasPhoto)
                      Image.network(
                        _photos[index],
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: AppColors.surfaceVariant,
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.broken_image_rounded,
                            size: 32,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    else
                      Container(
                        color: emptySlotBackground,
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.add_photo_alternate_rounded,
                              size: 32,
                              color: emptySlotIconColor,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Add',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: emptySlotTextColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (hasPhoto)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: GestureDetector(
                          onTap: () => unawaited(_removePhoto(index)),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.55),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.25),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    if (index == 0 && hasPhoto)
                      Positioned(
                        bottom: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withOpacity(0.85),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'MAIN',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    if (isDraggingOver)
                      Container(
                        color: AppThemeKit.rosePink.withOpacity(0.2),
                        child: Center(
                          child: Icon(
                            Icons.swap_vert_rounded,
                            color: AppThemeKit.rosePink,
                            size: 32,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ─────────────────────────────────────────────
  // BASIC INFO SECTION
  // ─────────────────────────────────────────────

  Widget _buildBasicInfoSection() {
    return _PreviewSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PreviewSectionTitle(
            icon: Icons.person_outline_rounded,
            label: 'Basic Info',
          ),
          const SizedBox(height: 16),
          _PreviewTextField(
            controller: _nameController,
            label: 'Name',
            icon: Icons.badge_outlined,
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 12),
          _PreviewTextField(
            controller: _branchController,
            label: 'Branch',
            icon: Icons.account_balance_outlined,
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 12),
          _PreviewTextField(
            controller: _yearController,
            label: 'Year',
            icon: Icons.calendar_today_outlined,
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // ABOUT ME SECTION
  // ─────────────────────────────────────────────

  Widget _buildAboutMeSection() {
    return _PreviewSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PreviewSectionTitle(
            icon: Icons.auto_awesome_outlined,
            label: 'About Me',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _bioController,
            minLines: 4,
            maxLines: 7,
            style: TextStyle(
              fontSize: 15,
              color: context.colors.textPrimary,
              height: 1.55,
            ),
            decoration: InputDecoration(
              labelText: 'Bio',
              hintText: 'Share a bit about yourself…',
              hintStyle: TextStyle(
                color: context.colors.textSecondary.withOpacity(0.6),
                fontSize: 14,
              ),
              labelStyle: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 13,
              ),
              filled: true,
              fillColor: context.colors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(_kFieldRadius),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(_kFieldRadius),
                borderSide: const BorderSide(color: _kPink, width: 1.4),
              ),
              contentPadding: const EdgeInsets.all(18),
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // MUSIC SECTION
  // ─────────────────────────────────────────────

  Widget _buildMusicSection() {
    final hasMusic = _profile.music != null;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
        gradient: Theme.of(context).brightness == Brightness.dark
            ? LinearGradient(
                colors: [
                  Color.alphaBlend(
                    const Color(0xFF8F7CFF).withOpacity(0.18),
                    context.colors.surface,
                  ),
                  Color.alphaBlend(
                    const Color(0xFF6C63FF).withOpacity(0.10),
                    context.colors.surface,
                  ),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: Theme.of(context).brightness == Brightness.dark
            ? null
            : context.colors.surface,
        border: Theme.of(context).brightness == Brightness.dark
            ? Border.all(
                color: const Color(0xFF8F7CFF).withOpacity(0.15),
                width: 0.8,
              )
            : null,
        borderRadius: BorderRadius.circular(_kCardRadius),
        boxShadow: [
          if (hasMusic)
            BoxShadow(
              color: _kPink.withOpacity(0.18),
              blurRadius: 32,
              spreadRadius: 2,
              offset: const Offset(0, 10),
            )
          else
            BoxShadow(
              color: context.colors.textPrimary.withOpacity(0.06),
              blurRadius: 22,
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
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [_kPinkLight, _kPink],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.headphones_rounded,
                      color: Colors.white, size: 16),
                ),
                const SizedBox(width: 10),
                Text(
                  'Your Vibe',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: context.colors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(width: 6),
                const Text('🎧', style: TextStyle(fontSize: 16)),
              ],
            ),
            const SizedBox(height: 16),
            ProfileMusicCard(
              music: _profile.music,
              onChooseSong: _handleChooseMusic,
              onChangeSong: _handleChooseMusic,
              onRemoveSong:
                  _profile.music != null ? _handleRemoveMusic : null,
              onPreview: _handlePreviewMusic,
              showPreviewButton: true,
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // INTERESTS SECTION
  // ─────────────────────────────────────────────

  Widget _buildInterestsSection() {
    return _PreviewSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_kLavender, Color(0xFFD8C8FF)],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.interests_rounded,
                    color: _kLavenderAccent, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Interests',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: context.colors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              GestureDetector(
                onTap: _addCustomInterest,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: _kPinkSoft,
                    borderRadius: BorderRadius.circular(20),
                    border:
                        Border.all(color: _kPink.withOpacity(0.3), width: 1),
                  ),
                  child: const Text(
                    '+ Add',
                    style: TextStyle(
                      color: _kPink,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 12,
            children: [
              ...kInterestOptions.map(
                (interest) => _PreviewInterestChip(
                  label: interest,
                  isSelected: _selectedInterests.contains(interest),
                  onTap: () => _toggleInterest(interest),
                ),
              ),
              ..._selectedInterests
                  .where((i) => !kInterestOptions.contains(i))
                  .map(
                    (interest) => _PreviewInterestChip(
                      label: interest,
                      isSelected: true,
                      isCustom: true,
                      onTap: () => _toggleInterest(interest),
                    ),
                  ),
            ],
          ),
        ],
      ),
    );
  }

// ─────────────────────────────────────────────
  // UPGRADED PROMPTS SECTION
  // ─────────────────────────────────────────────

  Widget _buildPromptsSection() {
    final prompts = _profile.prompts;
    return _PreviewSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_kPinkLight, _kPink],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.chat_bubble_outline_rounded,
                    color: Colors.white, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Profile Prompts',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: context.colors.textPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                    Text(
                      'Conversation starters',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: context.colors.textSecondary.withOpacity(0.5),
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => AppNavigator.pushNamed(context, AppRoutes.editPrompts),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: _kPinkSoft,
                    borderRadius: BorderRadius.circular(20),
                    border:
                        Border.all(color: _kPink.withOpacity(0.3), width: 1),
                  ),
                  child: Text(
                    prompts.isEmpty ? '+ Add' : 'Manage',
                    style: const TextStyle(
                      color: _kPink,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (prompts.isNotEmpty)
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: prompts.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final prompt = prompts[index];
                return Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: context.colors.background.withOpacity(0.35),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _kPink.withOpacity(0.12),
                      width: 1,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -8,
                          bottom: -18,
                          child: Icon(
                            Icons.format_quote_rounded,
                            size: 80,
                            color: _kPink.withOpacity(0.06),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: _kPink,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      prompt.question.toUpperCase(),
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: _kPink,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                '"${prompt.answer}"',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: context.colors.textPrimary,
                                  fontStyle: FontStyle.italic,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            )
          else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              decoration: BoxDecoration(
                color: context.colors.background.withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: context.colors.textSecondary.withOpacity(0.06),
                  style: BorderStyle.solid,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Let your profile speak 💬',
                    style: TextStyle(
                      color: context.colors.textPrimary.withOpacity(0.8),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Add personality traits and text micro-narratives to break the ice contextually.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.colors.textSecondary.withOpacity(0.5),
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // STICKY SAVE BUTTON
  // ─────────────────────────────────────────────

  Widget _buildStickySaveButton() {
    final shouldShow = _hasChanges;

    return AnimatedSlide(
      offset: shouldShow ? Offset.zero : const Offset(0, 1.5),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: shouldShow ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 300),
        child: IgnorePointer(
          ignoring: !shouldShow,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
              child: _PreviewSaveButton(
                isSaving: _isSaving,
                hasChanges: _hasChanges,
                shimmerAnim: _shimmerAnim,
                onTap: _save,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// REUSABLE COMPONENTS
// ─────────────────────────────────────────────

class _PreviewSectionCard extends StatelessWidget {
  const _PreviewSectionCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(_kCardRadius),
        boxShadow: [
          BoxShadow(
            color: context.colors.textPrimary.withOpacity(0.055),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: child,
      ),
    );
  }
}

class _PreviewSectionTitle extends StatelessWidget {
  const _PreviewSectionTitle({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_kPinkLight, _kPink],
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.white, size: 16),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: context.colors.textPrimary,
            letterSpacing: -0.2,
          ),
        ),
      ],
    );
  }
}

class _PreviewTextField extends StatelessWidget {
  const _PreviewTextField({
    required this.controller,
    required this.label,
    required this.icon,
    this.textCapitalization = TextCapitalization.none,
    this.minLines = 1,
    this.maxLines = 1,
    this.hintText,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextCapitalization textCapitalization;
  final int minLines;
  final int maxLines;
  final String? hintText;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      textCapitalization: textCapitalization,
      minLines: minLines,
      maxLines: maxLines,
      style: TextStyle(
        fontSize: 15,
        color: context.colors.textPrimary,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        prefixIcon: Icon(icon, color: _kPink, size: 20),
        labelStyle:
            TextStyle(color: context.colors.textSecondary, fontSize: 13),
        hintStyle: TextStyle(
          color: context.colors.textSecondary.withOpacity(0.6),
          fontSize: 14,
        ),
        filled: true,
        fillColor: context.colors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_kFieldRadius),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_kFieldRadius),
          borderSide: const BorderSide(color: _kPink, width: 1.4),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }
}

class _PreviewInterestChip extends StatefulWidget {
  const _PreviewInterestChip({
    required this.label,
    required this.isSelected,
    this.isCustom = false,
    this.onTap,
  });

  final String label;
  final bool isSelected;
  final bool isCustom;
  final VoidCallback? onTap;

  @override
  State<_PreviewInterestChip> createState() => _PreviewInterestChipState();
}

class _PreviewInterestChipState extends State<_PreviewInterestChip>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        duration: const Duration(milliseconds: 130), vsync: this);
    _scale = Tween(begin: 1.0, end: 0.9)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap != null ? (_) => _ctrl.forward() : null,
      onTapUp: widget.onTap != null
          ? (_) {
              _ctrl.reverse();
              widget.onTap!();
            }
          : null,
      onTapCancel: widget.onTap != null ? () => _ctrl.reverse() : null,
      child: ScaleTransition(
        scale: _scale,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            gradient: widget.isSelected
                ? const LinearGradient(colors: [_kPinkLight, _kPink])
                : null,
            color: widget.isSelected ? null : context.colors.surface,
            borderRadius: BorderRadius.circular(_kChipRadius),
            border: Border.all(
              color: widget.isSelected
                  ? Colors.transparent
                  : context.colors.border,
              width: 1.2,
            ),
            boxShadow: widget.isSelected
                ? [
                    BoxShadow(
                      color: _kPink.withOpacity(0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.isSelected) ...[
                const Icon(Icons.check_rounded,
                    size: 16, color: Colors.white),
                const SizedBox(width: 5),
              ],
              Text(
                widget.label,
                style: TextStyle(
                  fontWeight: widget.isSelected
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: widget.isSelected
                      ? Colors.white
                      : context.colors.textSecondary,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewSaveButton extends StatefulWidget {
  const _PreviewSaveButton({
    required this.isSaving,
    required this.hasChanges,
    required this.shimmerAnim,
    required this.onTap,
  });

  final bool isSaving;
  final bool hasChanges;
  final Animation<double> shimmerAnim;
  final VoidCallback onTap;

  @override
  State<_PreviewSaveButton> createState() => _PreviewSaveButtonState();
}

class _PreviewSaveButtonState extends State<_PreviewSaveButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _pressCtrl;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
        duration: const Duration(milliseconds: 130), vsync: this);
    _scaleAnim = Tween(begin: 1.0, end: 0.97)
        .animate(CurvedAnimation(parent: _pressCtrl, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails d) {
    if (widget.hasChanges && !widget.isSaving) _pressCtrl.forward();
  }

  void _handleTapUp(TapUpDetails d) {
    _pressCtrl.reverse();
    if (widget.hasChanges && !widget.isSaving) widget.onTap();
  }

  void _handleTapCancel() => _pressCtrl.reverse();

  @override
  Widget build(BuildContext context) {
    final isActive = widget.hasChanges && !widget.isSaving;

    return ScaleTransition(
      scale: _scaleAnim,
      child: GestureDetector(
        onTapDown: _handleTapDown,
        onTapUp: _handleTapUp,
        onTapCancel: _handleTapCancel,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          height: 60,
          decoration: BoxDecoration(
            gradient: isActive
                ? const LinearGradient(
                    colors: [_kPinkLight, _kPink],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : LinearGradient(
                    colors: [
                      context.colors.surface,
                      context.colors.border,
                    ],
                  ),
            borderRadius: BorderRadius.circular(30),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: _kPink.withOpacity(0.32),
                      blurRadius: 24,
                      spreadRadius: 1,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : [],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (isActive)
                AnimatedBuilder(
                  animation: widget.shimmerAnim,
                  builder: (context, _) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(30),
                      child: ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (bounds) {
                          return LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            stops: [
                              (widget.shimmerAnim.value - 0.4)
                                  .clamp(0.0, 1.0),
                              widget.shimmerAnim.value.clamp(0.0, 1.0),
                              (widget.shimmerAnim.value + 0.4)
                                  .clamp(0.0, 1.0),
                            ],
                            colors: const [
                              Colors.transparent,
                              Color(0x22FFFFFF),
                              Colors.transparent,
                            ],
                          ).createShader(bounds);
                        },
                        child: Container(
                          width: double.infinity,
                          height: 60,
                          color: context.colors.surface,
                        ),
                      ),
                    );
                  },
                ),
              widget.isSaving
                  ? SizedBox(
                      height: 24,
                      width: 24,
                      child: AmorLoader(
                        size: 20,
                        color: context.colors.surface,
                      ),
                    )
                  : Text(
                      isActive ? 'Save Changes' : 'No Changes',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                        color: isActive
                            ? Colors.white
                            : context.colors.textSecondary.withOpacity(0.7),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}