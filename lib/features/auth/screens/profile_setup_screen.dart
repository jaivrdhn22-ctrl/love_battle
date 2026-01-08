import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/storage_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/app_textfield.dart';
import '../../../shared/widgets/buttons.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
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
  Set<String> _selectedInterests = {};
  bool _isLoading = false;
  bool _isUploading = false;
  String? _userEmail;
  String? _userGender;

  // Available interests
  static const List<String> _availableInterests = [
    'Music',
    'Gym',
    'Movies',
    'Travel',
    'Coding',
    'Gaming',
    'Books',
    'Photography',
    'Party',
    'Calm',
    'Extrovert',
    'Introvert',
    'Sports',
    'Tech',
    'Adventure',
    'Art',
    'Dance',
    'Food',
    'Nature',
    'Fashion',
  ];

  @override
  void initState() {
    super.initState();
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
            if (userData['interests'] != null) {
              _selectedInterests = Set<String>.from(
                (userData['interests'] as List).map((e) => e.toString())
              );
            }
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

  void _toggleInterest(String interest) {
    setState(() {
      if (_selectedInterests.contains(interest)) {
        _selectedInterests.remove(interest);
      } else {
        _selectedInterests.add(interest);
      }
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

    // Validate interests
    if (_selectedInterests.length < 3) {
      _showSnackBar('Please select at least 3 interests');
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
        interests: _selectedInterests.toList(),
      );

      if (mounted) {
        // Check if questionnaire needs to be shown (for new users)
        final userData = await _userService.getCurrentUserData();
        final homeSeen = userData?['home_seen'] ?? false;
        
        if (homeSeen == false) {
          // New user: navigate to questionnaire
          // Set q_completed=false to ensure questionnaire shows
          final userDoc = _userService.currentUserDoc;
          if (userDoc != null) {
            await userDoc.set({
              'q_completed': false,
            }, SetOptions(merge: true));
          }
          Navigator.pushReplacementNamed(
            context,
            AppRoutes.soulmateQuestions,
          );
        } else {
          // Returning user: navigate to universe page
          Navigator.pushReplacementNamed(
            context,
            AppRoutes.universe,
          );
        }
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
        title: const Text('Complete Your Profile'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppUI.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Photo Upload Section
                _buildPhotoSection(theme),
                const SizedBox(height: AppUI.xl),

                // Name (Editable)
                AppTextField(
                  controller: _nameController,
                  labelText: 'Name *',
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
                  labelText: 'Course *',
                  hintText: 'e.g., B.Tech, MBA, BBA',
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Course is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppUI.md),

                // Branch
                AppTextField(
                  controller: _branchController,
                  labelText: 'Branch *',
                  hintText: 'e.g., CSE, ECE, MBA',
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Branch is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppUI.md),

                // Year
                AppTextField(
                  controller: _yearController,
                  labelText: 'Year *',
                  hintText: 'e.g., 1st Year, 2nd Year, 3rd Year',
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Year is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppUI.md),

                // Age
                AppTextField(
                  controller: _ageController,
                  labelText: 'Age *',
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
                const SizedBox(height: AppUI.md),

                // About Me
                AppTextField(
                  controller: _aboutController,
                  labelText: 'About Me',
                  hintText: 'Tell us about yourself (optional)',
                  maxLines: 4,
                ),
                const SizedBox(height: AppUI.lg),

                // Interests Section
                _buildInterestsSection(theme),
                const SizedBox(height: AppUI.xl),

                // Save Button
                PremiumCTAButton(
                  label: _isLoading || _isUploading
                      ? (_isUploading ? 'Uploading photos...' : 'Saving...')
                      : 'Complete Profile',
                  onPressed: (_isLoading || _isUploading) ? null : _saveProfile,
                  showGradient: true,
                ),
                const SizedBox(height: AppUI.lg),
              ],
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
          'Photos *',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppUI.sm),
        Text(
          'Add up to 5 photos (minimum 1 required)',
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppUI.md),
        SizedBox(
          height: 120,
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
      width: 120,
      height: 120,
      margin: const EdgeInsets.only(right: AppUI.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppUI.r16),
        border: Border.all(color: AppColors.border),
      ),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppUI.r16),
            child: isNetwork && imageUrl != null
                ? Image.network(
                    imageUrl,
                    width: 120,
                    height: 120,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: AppColors.surfaceVariant,
                        child: const Icon(Icons.broken_image),
                      );
                    },
                  )
                : imageFile != null
                    ? Image.file(
                        imageFile,
                        width: 120,
                        height: 120,
                        fit: BoxFit.cover,
                      )
                    : const SizedBox(),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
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
        width: 120,
        height: 120,
        margin: const EdgeInsets.only(right: AppUI.sm),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppUI.r16),
          border: Border.all(
            color: AppColors.primary,
            width: 2,
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_photo_alternate,
              color: AppColors.primary,
              size: 32,
            ),
            const SizedBox(height: AppUI.xs),
            Text(
              'Add Photo',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildInterestsSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Interests *',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppUI.xs),
        Text(
          'Select at least 3 interests',
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppUI.md),
        Wrap(
          spacing: AppUI.sm,
          runSpacing: AppUI.sm,
          children: _availableInterests.map((interest) {
            final isSelected = _selectedInterests.contains(interest);
            return GestureDetector(
              onTap: () => _toggleInterest(interest),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppUI.md,
                  vertical: AppUI.xs,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.border,
                    width: 1.5,
                  ),
                ),
                child: Text(
                  interest,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: isSelected
                        ? AppColors.onPrimary
                        : AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        if (_selectedInterests.length > 0 && _selectedInterests.length < 3)
          Padding(
            padding: const EdgeInsets.only(top: AppUI.sm),
            child: Text(
              'Select ${3 - _selectedInterests.length} more interest${3 - _selectedInterests.length > 1 ? 's' : ''}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.error,
              ),
            ),
          ),
      ],
    );
  }
}

