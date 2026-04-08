import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/config/dev_flags.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/storage_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/buttons.dart';

class PhotoUploadPremiumScreen extends StatefulWidget {
  const PhotoUploadPremiumScreen({super.key});

  @override
  State<PhotoUploadPremiumScreen> createState() => _PhotoUploadPremiumScreenState();
}

class _PhotoUploadPremiumScreenState extends State<PhotoUploadPremiumScreen>
    with TickerProviderStateMixin {
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  final StorageService _storageService = StorageService();
  
  List<File> _selectedPhotos = [];
  List<String> _uploadedPhotoUrls = [];
  bool _isLoading = false;
  bool _isUploading = false;
  
  // Photo card animations
  final Map<int, AnimationController> _cardScaleControllers = {};
  final Map<int, AnimationController> _photoFadeControllers = {};
  final Map<int, AnimationController> _photoGlowControllers = {};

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
    _loadExistingPhotos();
  }

  Future<void> _loadExistingPhotos() async {
    try {
      final user = _authService.currentUser;
      if (user == null) return;

      final userData = await _userService.getCurrentUserData();
      if (userData != null && userData['photos'] != null) {
        setState(() {
          _uploadedPhotoUrls = List<String>.from(
            (userData['photos'] as List).map((e) => e.toString())
          ).where((url) => url.isNotEmpty).toList();
        });
        
        // Trigger fade-in animations for existing photos
        Future.delayed(const Duration(milliseconds: 100), () {
          if (mounted) {
            for (int i = 0; i < _uploadedPhotoUrls.length; i++) {
              final fadeController = _getPhotoFadeController(i);
              fadeController.forward();
            }
          }
        });
      }
    } catch (e) {
      // Ignore errors
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    for (var controller in _cardScaleControllers.values) {
      controller.dispose();
    }
    for (var controller in _photoFadeControllers.values) {
      controller.dispose();
    }
    for (var controller in _photoGlowControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }
  
  AnimationController _getCardScaleController(int index) {
    if (!_cardScaleControllers.containsKey(index)) {
      _cardScaleControllers[index] = AnimationController(
        duration: const Duration(milliseconds: 150),
        vsync: this,
      );
    }
    return _cardScaleControllers[index]!;
  }
  
  AnimationController _getPhotoFadeController(int index) {
    if (!_photoFadeControllers.containsKey(index)) {
      _photoFadeControllers[index] = AnimationController(
        duration: const Duration(milliseconds: 400),
        vsync: this,
      );
    }
    return _photoFadeControllers[index]!;
  }
  
  AnimationController _getPhotoGlowController(int index) {
    if (!_photoGlowControllers.containsKey(index)) {
      _photoGlowControllers[index] = AnimationController(
        duration: const Duration(milliseconds: 300),
        vsync: this,
      );
    }
    return _photoGlowControllers[index]!;
  }

  Future<void> _pickPhotos() async {
    final totalPhotos = _selectedPhotos.length + _uploadedPhotoUrls.length;
    if (totalPhotos >= 6) {
      _showSnackBar('You can upload up to 6 photos');
      return;
    }

    try {
      final file = await _storageService.pickImageFromGallery();
      if (file != null && mounted) {
        final newIndex = totalPhotos;
        setState(() {
          _selectedPhotos.add(file);
        });
        
        // Trigger fade-in and glow animations
        final fadeController = _getPhotoFadeController(newIndex);
        final glowController = _getPhotoGlowController(newIndex);
        fadeController.forward();
        glowController.forward().then((_) {
          glowController.reverse();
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

  Future<void> _savePhotosAndContinue() async {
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

      // Update photos in Firestore - set both photos and photoUrls for consistency
      final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
      
      if (userDoc.exists) {
        await userDoc.reference.update({
          'photos': allPhotoUrls,
          'photoUrls': allPhotoUrls,
          'profilePhotoUrl': allPhotoUrls.isNotEmpty ? allPhotoUrls.first : '',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      if (mounted) {
        // TEMPORARY BYPASS: Skip face verification if DevFlags.disableFaceVerification is true
        if (DevFlags.disableFaceVerification) {
          // Navigate directly to interests screen
          AppNavigator.pushReplacementNamed(
            context,
            AppRoutes.interests,
          );
        } else {
          // Navigate to face verification transition screen
          AppNavigator.pushReplacementNamed(
            context,
            AppRoutes.faceVerificationTransition,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Failed to save photos: ${e.toString()}');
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
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: Column(
              children: [
                // TOP SECTION - Premium heading with stronger typography
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Add your best photos',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w700,
                          color: AppThemeKit.textPrimary,
                          letterSpacing: 0.2,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Profiles with clear photos get more matches',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          color: AppThemeKit.textSecondary.withOpacity(0.7),
                          height: 1.4,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ],
                  ),
                ),

                // MIDDLE SECTION - Photo Grid (Scrollable)
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                    child: _buildPhotoGrid(),
                  ),
                ),

                // BOTTOM SECTION - Floating glass effect with tips and Continue Button
                Container(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.95),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 20,
                        spreadRadius: 0,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Tips text
                          Text(
                            'Add at least 2 photos to continue',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              color: AppThemeKit.textSecondary.withOpacity(0.8),
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 16),
                          
                          // Tips row - Modern chips with equal spacing
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _buildTipChip('Face visible'),
                              _buildTipChip('Good lighting'),
                              _buildTipChip('No group photos'),
                            ],
                          ),
                          const SizedBox(height: 28),
                          
                          // Continue button
                          PremiumCTAButton(
                            label: _isLoading || _isUploading
                                ? (_isUploading ? 'Uploading photos...' : 'Saving...')
                                : 'Continue',
                            onPressed: (_isLoading || _isUploading) ? null : _savePhotosAndContinue,
                            showGradient: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTipChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: AppThemeKit.surfaceVariant.withOpacity(0.8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppThemeKit.border.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: AppThemeKit.textSecondary.withOpacity(0.9),
          letterSpacing: 0.1,
        ),
      ),
    );
  }

  // Build 2x3 photo grid - Clean Tinder style
  Widget _buildPhotoGrid() {
    // Build list of all photos
    final List<_PhotoItemWithIndex> allPhotos = [];
    int index = 0;
    for (var url in _uploadedPhotoUrls) {
      allPhotos.add(_PhotoItemWithIndex(
        photo: _PhotoItem(url: url, isNetwork: true),
        index: index,
        isUploaded: true,
      ));
      index++;
    }
    for (var file in _selectedPhotos) {
      allPhotos.add(_PhotoItemWithIndex(
        photo: _PhotoItem(file: file),
        index: _uploadedPhotoUrls.length + allPhotos.length - _uploadedPhotoUrls.length,
        isUploaded: false,
      ));
    }
    
    // Clean 2x3 grid with generous spacing
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 0.75, // Portrait aspect ratio
      ),
      itemCount: 6,
      itemBuilder: (context, index) {
        final photoItem = allPhotos.length > index ? allPhotos[index] : null;
        return _buildPhotoCard(
          index,
          photoItem,
          isMainPhoto: index == 0,
        );
      },
    );
  }

  // Build individual photo card - Premium polished Tinder/Bumble style
  Widget _buildPhotoCard(
    int position,
    _PhotoItemWithIndex? photoItem, {
    bool isMainPhoto = false,
  }) {
    final hasPhoto = photoItem != null;
    final totalPhotos = _selectedPhotos.length + _uploadedPhotoUrls.length;
    final canAddMore = totalPhotos < 6;
    final isEmpty = !hasPhoto && canAddMore;
    
    final scaleController = _getCardScaleController(position);
    final scaleAnimation = Tween<double>(begin: 1.0, end: 0.97).animate(
      CurvedAnimation(parent: scaleController, curve: Curves.easeOut),
    );
    
    final fadeController = hasPhoto ? _getPhotoFadeController(position) : null;
    final fadeAnimation = fadeController != null
        ? Tween<double>(begin: 0.0, end: 1.0).animate(
            CurvedAnimation(parent: fadeController, curve: Curves.easeOut),
          )
        : null;
    
    final glowController = hasPhoto ? _getPhotoGlowController(position) : null;
    final glowAnimation = glowController != null
        ? Tween<double>(begin: 0.0, end: 1.0).animate(
            CurvedAnimation(parent: glowController, curve: Curves.easeOut),
          )
        : null;
    
    // Initialize fade animation if photo exists
    if (hasPhoto && fadeController != null && !fadeController.isCompleted) {
      fadeController.forward();
    }
    
    return GestureDetector(
      onTapDown: isEmpty ? (_) {
        scaleController.forward();
        HapticFeedback.lightImpact();
      } : null,
      onTapUp: isEmpty ? (_) {
        scaleController.reverse();
        _pickPhotos();
      } : null,
      onTapCancel: isEmpty ? () {
        scaleController.reverse();
      } : null,
      child: ScaleTransition(
        scale: scaleAnimation,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            color: isEmpty ? AppThemeKit.surfaceVariant : Colors.transparent,
            border: Border.all(
              color: isMainPhoto && hasPhoto
                  ? AppThemeKit.rosePink.withOpacity(0.5)
                  : AppThemeKit.border.withOpacity(0.4),
              width: isMainPhoto && hasPhoto ? 2 : 1,
            ),
            boxShadow: [
              // Soft premium shadow
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 16,
                spreadRadius: 0,
                offset: const Offset(0, 4),
              ),
              // Subtle inner highlight
              BoxShadow(
                color: Colors.white.withOpacity(0.3),
                blurRadius: 8,
                spreadRadius: -2,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Stack(
              children: [
                // Photo or empty state
                if (hasPhoto)
                  AnimatedBuilder(
                    animation: fadeAnimation ?? const AlwaysStoppedAnimation(1.0),
                    builder: (context, child) {
                      return Opacity(
                        opacity: fadeAnimation?.value ?? 1.0,
                        child: child,
                      );
                    },
                    child: AnimatedBuilder(
                      animation: glowAnimation ?? const AlwaysStoppedAnimation(0.0),
                      builder: (context, child) {
                        final glowValue = glowAnimation?.value ?? 0.0;
                        return Container(
                          decoration: glowValue > 0
                              ? BoxDecoration(
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppThemeKit.rosePink.withOpacity(0.3 * glowValue),
                                      blurRadius: 20 * glowValue,
                                      spreadRadius: 5 * glowValue,
                                    ),
                                  ],
                                )
                              : null,
                          child: child,
                        );
                      },
                      child: _buildPhotoWidget(photoItem.photo),
                    ),
                  )
                else if (isEmpty)
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppThemeKit.surfaceVariant,
                          AppThemeKit.surfaceVariant.withOpacity(0.7),
                        ],
                      ),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: AppThemeKit.rosePink.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.add_rounded,
                              color: AppThemeKit.rosePink,
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Add photo',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppThemeKit.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              
                // Main photo label - Very subtle
                if (isMainPhoto && hasPhoto)
                  Positioned(
                    top: 10,
                    left: 10,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.4),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Main photo',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withOpacity(0.95),
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              
                // Remove button
                if (hasPhoto)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: GestureDetector(
                      onTap: () {
                        if (photoItem.isUploaded) {
                          _removeUploadedPhoto(photoItem.index);
                        } else {
                          _removePhoto(photoItem.index - _uploadedPhotoUrls.length);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.95),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.15),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          color: AppThemeKit.textPrimary,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoWidget(dynamic photo) {
    if (photo is _PhotoItem) {
      if (photo.isNetwork && photo.url != null) {
        return Image.network(
          photo.url!,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              color: Colors.grey[800],
              child: const Icon(Icons.broken_image, color: Colors.white54),
            );
          },
        );
      } else if (photo.file != null) {
        return Image.file(
          photo.file!,
          fit: BoxFit.cover,
        );
      }
    }
    return Container(color: Colors.grey[800]);
  }


}

// Helper class for photo items
class _PhotoItem {
  final String? url;
  final File? file;
  final bool isNetwork;

  _PhotoItem({this.url, this.file, this.isNetwork = false});
}

// Helper class for photo items with index
class _PhotoItemWithIndex {
  final _PhotoItem photo;
  final int index;
  final bool isUploaded;

  _PhotoItemWithIndex({
    required this.photo,
    required this.index,
    required this.isUploaded,
  });
}

