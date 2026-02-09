import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/theme.dart';
import '../../../core/state/user_state.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/services/storage_service.dart';
import '../../../shared/widgets/card.dart';
import '../models/profile_model.dart';

class ProfilePreviewScreen extends StatefulWidget {
  const ProfilePreviewScreen({super.key});

  @override
  State<ProfilePreviewScreen> createState() => _ProfilePreviewScreenState();
}

class _ProfilePreviewScreenState extends State<ProfilePreviewScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late AmityProfile _profile;
  final UserService _userService = UserService();
  final AuthService _authService = AuthService();
  final StorageService _storageService = StorageService();
  
  // Photo management state
  List<String> _photos = [];
  bool _isUploading = false;
  int? _draggedIndex;

  @override
  void initState() {
    super.initState();
    // Default tab is 0 (Your Profile)
    _tabController = TabController(length: 2, vsync: this, initialIndex: 0);
    _profile = userProfileNotifier.value;
    _photos = [..._profile.validPhotos];
    // Ensure we have 6 slots
    while (_photos.length < 6) {
      _photos.add('');
    }
    _photos = _photos.take(6).toList();
    
    // Listen to profile changes
    userProfileNotifier.addListener(_onProfileChanged);
  }

  void _onProfileChanged() {
    if (!mounted) return;
    final updatedProfile = userProfileNotifier.value;
    // Update if profile ID matches (our own profile) and photos changed
    if (updatedProfile.id == _profile.id) {
      final currentPhotos = _profile.validPhotos;
      final newPhotos = updatedProfile.validPhotos;
      // Check if photos actually changed (count or content)
      if (newPhotos.length != currentPhotos.length ||
          !newPhotos.every((p) => currentPhotos.contains(p)) ||
          !currentPhotos.every((p) => newPhotos.contains(p))) {
        setState(() {
          _profile = updatedProfile;
          final photoList = [...updatedProfile.validPhotos];
          while (photoList.length < 6) {
            photoList.add('');
          }
          _photos = photoList.take(6).toList();
        });
      } else {
        // Update profile even if photos didn't change (for name, bio, etc.)
        setState(() {
          _profile = updatedProfile;
        });
      }
    }
  }

  @override
  void dispose() {
    userProfileNotifier.removeListener(_onProfileChanged);
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _addPhoto(int index) async {
    if (_isUploading) return;
    
    try {
      final file = await _storageService.pickImageFromGallery();
      if (file == null || !mounted) return;

      setState(() => _isUploading = true);

      final user = _authService.currentUser;
      if (user == null) {
        throw Exception('No authenticated user');
      }

      // Upload photo
      final url = await _storageService.uploadUserPhoto(
        file,
        user.uid,
        index + 1,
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

  void _removePhoto(int index) {
    if (_photos[index].isEmpty) return;
    
    setState(() {
      _photos[index] = '';
      // Compact the list - move all non-empty photos to the front
      final nonEmpty = _photos.where((p) => p.isNotEmpty).toList();
      _photos = [...nonEmpty];
      while (_photos.length < 6) {
        _photos.add('');
      }
    });
    _savePhotos();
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
      final cleanedPhotos = _photos
          .where((p) => p.trim().isNotEmpty)
          .toList();
      
      await _userService.updateProfilePhotos(cleanedPhotos);
      
      // Update local state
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: AppColors.textPrimary,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Profile Preview',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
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
          unselectedLabelColor: theme.colorScheme.onSurface.withOpacity(0.5),
          tabs: const [
            Tab(text: 'Your Profile'),
            Tab(text: 'Manage Photos'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        physics: const BouncingScrollPhysics(),
        children: [
          _buildProfileView(theme),
          _buildPhotoManager(theme),
        ],
      ),
    );
  }

  Widget _buildProfileView(ThemeData theme) {
    // Use PremiumProfileCard - exact same UI as discover/swipe profile
    // Hide profile button and amor branding in preview mode
    return PremiumProfileCard(
      profile: _profile,
      hideProfileButton: true,
      hideAmorText: true,
    );
  }

  Widget _buildPhotoManager(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Add up to 6 photos. First photo is your main profile photo.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 16),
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
            itemBuilder: (context, index) {
              return _buildPhotoSlot(theme, index);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoSlot(ThemeData theme, int index) {
    final hasPhoto = _photos[index].isNotEmpty;
    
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
            color: hasPhoto ? null : AppColors.surfaceVariant,
          ),
          child: hasPhoto
              ? null
              : Icon(
                  Icons.add_photo_alternate_rounded,
                  size: 32,
                  color: AppColors.textSecondary,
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
                      : theme.colorScheme.outlineVariant.withOpacity(0.3),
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
                        color: AppColors.surfaceVariant,
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.add_photo_alternate_rounded,
                              size: 32,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Add',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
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
                          onTap: () => _removePhoto(index),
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
                            horizontal: 8,
                            vertical: 4,
                          ),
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
}


