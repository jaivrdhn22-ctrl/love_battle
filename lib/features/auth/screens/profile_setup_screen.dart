import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/utils/safe_state_reset_mixin.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/storage_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/app_textfield.dart';
import '../../../shared/widgets/buttons.dart';

class ProfileBasicsScreen extends StatefulWidget {
  const ProfileBasicsScreen({super.key});

  @override
  State<ProfileBasicsScreen> createState() => _ProfileBasicsScreenState();
}

class _ProfileBasicsScreenState extends State<ProfileBasicsScreen>
    with TickerProviderStateMixin, SafeStateResetMixin {
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  final StorageService _storageService = StorageService();
  
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _courseController = TextEditingController();
  final _branchController = TextEditingController();
  final _yearController = TextEditingController();
  final _ageController = TextEditingController();
  final _aboutController = TextEditingController();
  
  List<File> _selectedPhotos = [];
  List<String> _uploadedPhotoUrls = [];
  bool _isLoading = false;
  bool _isUploading = false;

  @override
  bool get isLoadingActive => _isLoading || _isUploading;

  @override
  void resetLoadingState() {
    setState(() {
      _isLoading = false;
      _isUploading = false;
    });
  }
  String? _userEmail;
  String? _userGender;

  late AnimationController _entranceController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      duration: AppUI.med,
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _entranceController,
      curve: AppUI.curve,
    ));
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _entranceController,
      curve: AppUI.curve,
    ));
    _entranceController.forward();
    _loadUserData();
  }


  Future<void> _loadUserData() async {
    final user = _authService.currentUser;
    if (user != null) {
      setState(() {
        _userEmail = user.email;
        // Extract name from email (before @) and capitalize first letter
        String extractedName = '';
        if (user.email != null && user.email!.isNotEmpty) {
          final emailParts = user.email!.split('@');
          if (emailParts.isNotEmpty && emailParts[0].isNotEmpty) {
            final namePart = emailParts[0];
            // Capitalize first letter
            extractedName = namePart[0].toUpperCase() + 
                           (namePart.length > 1 ? namePart.substring(1) : '');
          }
        }
        _nameController.text = extractedName;
      });

      // Load existing user data
      try {
        final userData = await _userService.getCurrentUserData();
        if (userData != null) {
          setState(() {
            // Only override name if it exists in Firestore, otherwise keep email-extracted name
            if (userData['name'] != null && userData['name'].toString().isNotEmpty) {
              _nameController.text = userData['name'].toString();
            }
            _userGender = userData['gender']?.toString();
            _courseController.text = userData['course']?.toString() ?? '';
            _branchController.text = userData['branch']?.toString() ?? '';
            _yearController.text = userData['year']?.toString() ?? '';
            _ageController.text = userData['age']?.toString() ?? '';
            _aboutController.text = userData['about']?.toString() ?? '';
            if (userData['photos'] != null) {
              _uploadedPhotoUrls = List<String>.from(
                (userData['photos'] as List).map((e) => e.toString())
              ).where((url) => url.isNotEmpty).toList();
            }
          });
        }
      } catch (e) {
        // Ignore errors, start fresh
      }
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _nameController.dispose();
    _courseController.dispose();
    _branchController.dispose();
    _yearController.dispose();
    _ageController.dispose();
    _aboutController.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    final totalPhotos = _selectedPhotos.length + _uploadedPhotoUrls.length;
    if (totalPhotos >= 5) {
      _showSnackBar('You can upload up to 5 photos');
      return;
    }

    try {
      final file = await _storageService.pickImageFromGallery();
      if (file != null && mounted) {
        setState(() {
          _selectedPhotos.add(file);
        });
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Failed to pick image: ${e.toString()}');
      }
    }
  }

  void _removePhoto(int index) {
    setState(() {
      _selectedPhotos.removeAt(index);
    });
  }

  void _removeUploadedPhoto(int index) {
    setState(() {
      _uploadedPhotoUrls.removeAt(index);
    });
  }


  Future<List<String>> _uploadPhotos() async {
    final user = _authService.currentUser;
    if (user == null) {
      throw Exception('No authenticated user');
    }

    if (_selectedPhotos.isEmpty) {
      return [];
    }

    setState(() {
      _isUploading = true;
    });

    final uploadedUrls = <String>[];
    final startIndex = _uploadedPhotoUrls.length;
    final List<String> errors = [];

    // Upload all photos and collect URLs
    for (int i = 0; i < _selectedPhotos.length; i++) {
      try {
        final url = await _storageService.uploadUserPhoto(
          _selectedPhotos[i],
          user.uid,
          startIndex + i + 1,
        );
        
        // Only add non-empty URLs
        if (url.isNotEmpty) {
          uploadedUrls.add(url);
        } else {
          errors.add('Photo ${i + 1} uploaded but returned empty URL');
        }
      } catch (e) {
        errors.add('Photo ${i + 1}: ${e.toString()}');
        // Continue with other photos instead of throwing immediately
      }
    }

    setState(() {
      _isUploading = false;
    });

    // If no photos were successfully uploaded, throw error
    if (uploadedUrls.isEmpty && _selectedPhotos.isNotEmpty) {
      final errorMessage = errors.isNotEmpty 
          ? 'Failed to upload photos:\n${errors.join('\n')}'
          : 'Failed to upload photos. Please try again.';
      throw Exception(errorMessage);
    }

    // If some photos failed, show warning but continue
    if (errors.isNotEmpty && uploadedUrls.isNotEmpty) {
      if (mounted) {
        _showSnackBar('Some photos failed to upload, but ${uploadedUrls.length} photo(s) uploaded successfully');
      }
    }

    return uploadedUrls;
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // Validate photos
    final totalPhotos = _selectedPhotos.length + _uploadedPhotoUrls.length;
    if (totalPhotos == 0) {
      _showSnackBar('Please upload at least 1 photo');
      return;
    }


    setState(() {
      _isLoading = true;
    });

    try {
      final user = _authService.currentUser;
      if (user == null) {
        throw Exception('No authenticated user');
      }

      // Upload new photos first - wait for ALL uploads to complete
      List<String> newPhotoUrls = [];
      if (_selectedPhotos.isNotEmpty) {
        try {
          newPhotoUrls = await _uploadPhotos();
        } catch (e) {
          setState(() {
            _isLoading = false;
          });
          if (mounted) {
            _showSnackBar('Failed to upload photos: ${e.toString()}');
          }
          return;
        }
      }

      // Combine existing and new photo URLs, filter out empty/null URLs
      final allPhotoUrls = [
        ..._uploadedPhotoUrls.where((url) => url.isNotEmpty),
        ...newPhotoUrls.where((url) => url.isNotEmpty),
      ];

      // Validate we have at least one photo after filtering
      if (allPhotoUrls.isEmpty) {
        setState(() {
          _isLoading = false;
        });
        _showSnackBar('No valid photos to save. Please upload at least 1 photo.');
        return;
      }

      // Save to Firestore with proper format
      await _userService.saveProfileSetup(
        uid: user.uid,
        name: _nameController.text.trim().isNotEmpty 
            ? _nameController.text.trim() 
            : 'User',
        email: _userEmail ?? '',
        gender: _userGender ?? 'female',
        photos: allPhotoUrls,
        course: _courseController.text.trim(),
        branch: _branchController.text.trim(),
        year: _yearController.text.trim(),
        age: _ageController.text.trim(),
        about: _aboutController.text.trim(),
        interests: [], // Interests removed from this step
      );

      // Update onboarding step to interests
      await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .set({'onboardingStep': 'interests'}, SetOptions(merge: true));

      if (mounted) {
        // Navigate to face verification screen (mandatory before soulmate questions)
        Navigator.pushReplacementNamed(
          context,
          AppRoutes.faceVerification,
        );
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Failed to save profile: ${e.toString()}');
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: AppColors.background,
        title: const Text('Profile Basics'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: AppUI.lg, vertical: AppUI.xl),
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Photo Upload Section - Hero Element
                    _buildPhotoSection(theme),
                    const SizedBox(height: AppUI.xl + AppUI.md),

                    // Name
                    AppTextField(
                      controller: _nameController,
                      labelText: 'Name',
                      hintText: 'Enter your name',
                      textCapitalization: TextCapitalization.words,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Name is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppUI.lg),

                    // Course
                    AppTextField(
                      controller: _courseController,
                      labelText: 'Course',
                      hintText: 'e.g., B.Tech, MBA, BBA',
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Course is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppUI.lg),

                    // Branch
                    AppTextField(
                      controller: _branchController,
                      labelText: 'Branch',
                      hintText: 'e.g., CSE, ECE, MBA',
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Branch is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppUI.lg),

                    // Year
                    AppTextField(
                      controller: _yearController,
                      labelText: 'Year',
                      hintText: 'e.g., 1st Year, 2nd Year, 3rd Year',
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Year is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppUI.lg),

                    // Age
                    AppTextField(
                      controller: _ageController,
                      labelText: 'Age',
                      hintText: 'e.g., 20',
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Age is required';
                        }
                        final age = int.tryParse(value.trim());
                        if (age == null || age < 16 || age > 100) {
                          return 'Please enter a valid age';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppUI.lg),

                    // About Me
                    AppTextField(
                      controller: _aboutController,
                      labelText: 'About Me',
                      hintText: 'Tell us about yourself (optional)',
                      maxLines: 4,
                    ),
                    const SizedBox(height: AppUI.xl + AppUI.md),

                    // Continue Button
                    PremiumCTAButton(
                      label: _isLoading || _isUploading
                          ? (_isUploading ? 'Uploading photos...' : 'Saving...')
                          : 'Continue',
                      onPressed: (_isLoading || _isUploading) ? null : _saveProfile,
                      showGradient: false,
                    ),
                    const SizedBox(height: AppUI.lg),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoSection(ThemeData theme) {
    final totalPhotos = _selectedPhotos.length + _uploadedPhotoUrls.length;
    final canAddMore = totalPhotos < 5;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Photos',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: AppUI.xs),
        Text(
          'Add up to 5 photos',
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w300,
          ),
        ),
        const SizedBox(height: AppUI.lg),
        SizedBox(
          height: 160,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              // Existing uploaded photos
              ..._uploadedPhotoUrls.asMap().entries.map((entry) {
                final index = entry.key;
                final url = entry.value;
                return _buildPhotoItem(
                  imageUrl: url,
                  onRemove: () => _removeUploadedPhoto(index),
                  isNetwork: true,
                );
              }),
              // New selected photos
              ..._selectedPhotos.asMap().entries.map((entry) {
                final index = entry.key;
                final file = entry.value;
                return _buildPhotoItem(
                  imageFile: file,
                  onRemove: () => _removePhoto(index),
                  isNetwork: false,
                );
              }),
              // Add photo button
              if (canAddMore) _buildAddPhotoButton(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPhotoItem({
    File? imageFile,
    String? imageUrl,
    required VoidCallback onRemove,
    required bool isNetwork,
  }) {
    return Container(
      width: 160,
      height: 160,
      margin: const EdgeInsets.only(right: AppUI.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppUI.r20),
        border: Border.all(
          color: AppColors.border,
          width: 1.0,
        ),
      ),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppUI.r20),
            child: isNetwork && imageUrl != null
                ? Image.network(
                    imageUrl,
                    width: 160,
                    height: 160,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: AppColors.surfaceVariant,
                        child: const Icon(Icons.broken_image, color: AppColors.textSecondary),
                      );
                    },
                  )
                : imageFile != null
                    ? Image.file(
                        imageFile,
                        width: 160,
                        height: 160,
                        fit: BoxFit.cover,
                      )
                    : const SizedBox(),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.error,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close,
                  color: AppColors.onError,
                  size: 16,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddPhotoButton() {
    return GestureDetector(
      onTap: _pickPhotos,
      child: Container(
        width: 160,
        height: 160,
        margin: const EdgeInsets.only(right: AppUI.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppUI.r20),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.4),
            width: 1.5,
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_photo_alternate_outlined,
              color: AppColors.primary.withValues(alpha: 0.7),
              size: 36,
            ),
            const SizedBox(height: AppUI.xs),
            Text(
              'Add Photo',
              style: TextStyle(
                color: AppColors.primary.withValues(alpha: 0.7),
                fontSize: 13,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }


}

