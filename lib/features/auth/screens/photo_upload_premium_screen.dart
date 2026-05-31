import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/theme/theme.dart';
import '../../../core/ui/global_background.dart';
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

  // Photo card animations — UNCHANGED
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
    unawaited(_userService.persistOnboardingStep(OnboardingSteps.photos));
  }

  Future<void> _loadExistingPhotos() async {
    try {
      final user = _authService.currentUser;
      if (user == null) return;

      final userData = await _userService.getCurrentUserData();
      if (userData != null && userData['photos'] != null) {
        setState(() {
          _uploadedPhotoUrls = List<String>.from(
            (userData['photos'] as List).map((e) => e.toString()),
          ).where((url) => url.isNotEmpty).toList();
        });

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

  // ─── Business logic — UNCHANGED ────────────────────────────────────────────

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

  Future<void> _removeUploadedPhoto(int index) async {
    if (index < 0 || index >= _uploadedPhotoUrls.length) return;

    final url = _uploadedPhotoUrls[index];
    try {
      await _storageService.deleteImage(url);
    } catch (e) {
      if (mounted) {
        _showSnackBar('Failed to delete photo: ${e.toString()}');
      }
      return;
    }

    if (!mounted) return;
    setState(() {
      _uploadedPhotoUrls.removeAt(index);
    });

    final user = _authService.currentUser;
    if (user == null) return;

    try {
      final photos = _uploadedPhotoUrls.where((u) => u.isNotEmpty).toList();
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
        'photos': photos,
        'profilePhotoUrl': photos.isNotEmpty ? photos.first : '',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (mounted) {
        _showSnackBar('Photo removed from storage but failed to update profile');
      }
    }
  }

  Future<List<String>> _uploadPhotos() async {
    final user = _authService.currentUser;
    if (user == null) throw Exception('No authenticated user');
    if (_selectedPhotos.isEmpty) return [];

    setState(() => _isUploading = true);

    final uploadedUrls = <String>[];
    final List<String> errors = [];

    for (int i = 0; i < _selectedPhotos.length; i++) {
      try {
        final url = await _storageService.uploadUserPhoto(
          _selectedPhotos[i],
          user.uid,
        );

        if (url.isNotEmpty) {
          uploadedUrls.add(url);
        } else {
          errors.add('Photo ${i + 1} uploaded but returned empty URL');
        }
      } catch (e) {
        errors.add('Photo ${i + 1}: ${e.toString()}');
      }
    }

    setState(() => _isUploading = false);

    if (uploadedUrls.isEmpty && _selectedPhotos.isNotEmpty) {
      final errorMessage = errors.isNotEmpty
          ? 'Failed to upload photos:\n${errors.join('\n')}'
          : 'Failed to upload photos. Please try again.';
      throw Exception(errorMessage);
    }

    if (errors.isNotEmpty && uploadedUrls.isNotEmpty && mounted) {
      _showSnackBar(
        'Some photos failed to upload, but ${uploadedUrls.length} photo(s) uploaded successfully',
      );
    }

    return uploadedUrls;
  }

  Future<void> _savePhotosAndContinue() async {
    final totalPhotos = _selectedPhotos.length + _uploadedPhotoUrls.length;
    if (totalPhotos == 0) {
      _showSnackBar('Please upload at least 1 photo');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = _authService.currentUser;
      if (user == null) throw Exception('No authenticated user');

      List<String> newPhotoUrls = [];
      if (_selectedPhotos.isNotEmpty) {
        try {
          newPhotoUrls = await _uploadPhotos();
        } catch (e) {
          setState(() => _isLoading = false);
          if (mounted) _showSnackBar('Failed to upload photos: ${e.toString()}');
          return;
        }
      }

      final allPhotoUrls = [
        ..._uploadedPhotoUrls.where((url) => url.isNotEmpty),
        ...newPhotoUrls.where((url) => url.isNotEmpty),
      ];

      if (allPhotoUrls.isEmpty) {
        setState(() => _isLoading = false);
        _showSnackBar('No valid photos to save. Please upload at least 1 photo.');
        return;
      }

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (userDoc.exists) {
        await userDoc.reference.update({
          'photos': allPhotoUrls,
          
          'profilePhotoUrl': allPhotoUrls.isNotEmpty ? allPhotoUrls.first : '',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({'onboardingStep': OnboardingSteps.music}, SetOptions(merge: true));

      if (mounted) {
        AppNavigator.pushReplacementNamed(
          context,
          AppRoutes.profileMusicOnboarding,
        );
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Failed to save photos: ${e.toString()}');
        setState(() => _isLoading = false);
      }
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  // ─── UI ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: GlobalBackground(
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: SlideTransition(
              position: _slideAnimation,
              child: Column(
                children: [
                  // ── Header ─────────────────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ✅ STEP 2 — textTheme + colorScheme.onBackground
                        Text(
                          'Add your best photos',
                          style: textTheme.headlineMedium?.copyWith(
                            color: colorScheme.onBackground,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Profiles with clear photos get more matches',
                          style: textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            height: 1.4,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ── Photo grid (scrollable) ─────────────────────────────
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                      child: _buildPhotoGrid(),
                    ),
                  ),

                  // ── Bottom panel ────────────────────────────────────────
                  // ✅ STEP 3 — Surface-aware glass panel; no white strip in dark mode
                  Container(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                    decoration: BoxDecoration(
                      color: isDark
                          ? colorScheme.surface.withOpacity(0.85)
                          : colorScheme.surface.withOpacity(0.95),
                      boxShadow: [
                        BoxShadow(
                          color: colorScheme.shadow.withOpacity(isDark ? 0.5 : 0.08),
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
                            Text(
                              'Add at least 2 photos to continue',
                              textAlign: TextAlign.center,
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 16),

                            // ✅ STEP 4 — Tip chips fully themed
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

                            PremiumCTAButton(
                              label: _isLoading || _isUploading
                                  ? (_isUploading ? 'Uploading photos...' : 'Saving...')
                                  : 'Continue',
                              onPressed:
                                  (_isLoading || _isUploading) ? null : _savePhotosAndContinue,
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
      ),
    );
  }

  // ✅ STEP 4 — Tip chip: colorScheme, rounder, slightly more padding
  Widget _buildTipChip(String text) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceVariant,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colorScheme.outlineVariant, width: 1),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.1,
            ),
      ),
    );
  }

  // ── Photo grid builder — structure UNCHANGED ────────────────────────────────
  Widget _buildPhotoGrid() {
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

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 0.75,
      ),
      itemCount: 6,
      itemBuilder: (context, index) {
        final photoItem = allPhotos.length > index ? allPhotos[index] : null;
        return _buildPhotoCard(index, photoItem, isMainPhoto: index == 0);
      },
    );
  }

  // ── Photo card — animations UNCHANGED, colors fully replaced ──────────────
  Widget _buildPhotoCard(
    int position,
    _PhotoItemWithIndex? photoItem, {
    bool isMainPhoto = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final hasPhoto = photoItem != null;
    final totalPhotos = _selectedPhotos.length + _uploadedPhotoUrls.length;
    final canAddMore = totalPhotos < 6;
    final isEmpty = !hasPhoto && canAddMore;

    // Animations — UNCHANGED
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

    if (hasPhoto && fadeController != null && !fadeController.isCompleted) {
      fadeController.forward();
    }

    return GestureDetector(
      onTapDown: isEmpty
          ? (_) {
              scaleController.forward();
              HapticFeedback.lightImpact();
            }
          : null,
      onTapUp: isEmpty
          ? (_) {
              scaleController.reverse();
              _pickPhotos();
            }
          : null,
      onTapCancel: isEmpty ? () => scaleController.reverse() : null,
      child: ScaleTransition(
        scale: scaleAnimation,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            // ✅ STEP 5 — Card surface from colorScheme
            color: isEmpty ? colorScheme.surfaceVariant : Colors.transparent,
            border: Border.all(
              // Brand accent for the main card, outline for the rest
              color: isMainPhoto && hasPhoto
                  ? AppThemeKit.rosePink.withOpacity(0.5)
                  : colorScheme.outlineVariant,
              width: isMainPhoto && hasPhoto ? 2 : 1,
            ),
            boxShadow: [
              // Depth shadow
              BoxShadow(
                color: colorScheme.shadow.withOpacity(0.08),
                blurRadius: 16,
                spreadRadius: 0,
                offset: const Offset(0, 4),
              ),
              // Inner highlight — subtle in dark, gentle in light
              BoxShadow(
                color: isDark
                    ? colorScheme.onSurface.withOpacity(0.04)
                    : colorScheme.onSurface.withOpacity(0.06),
                blurRadius: 8,
                spreadRadius: -2,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // ── Photo content ─────────────────────────────────────
                if (hasPhoto)
                  AnimatedBuilder(
                    animation: fadeAnimation ?? const AlwaysStoppedAnimation(1.0),
                    builder: (context, child) => Opacity(
                      opacity: fadeAnimation?.value ?? 1.0,
                      child: child,
                    ),
                    child: AnimatedBuilder(
                      animation: glowAnimation ?? const AlwaysStoppedAnimation(0.0),
                      builder: (context, child) {
                        final g = glowAnimation?.value ?? 0.0;
                        return Container(
                          decoration: g > 0
                              ? BoxDecoration(
                                  boxShadow: [
                                    BoxShadow(
                                      // Brand glow retained
                                      color: AppThemeKit.rosePink.withOpacity(0.3 * g),
                                      blurRadius: 20 * g,
                                      spreadRadius: 5 * g,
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

                // ── Empty slot ────────────────────────────────────────
                else if (isEmpty)
                  // ✅ STEP 6 — Empty state: colorScheme gradient + primary icon bg
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          colorScheme.surfaceVariant,
                          colorScheme.surfaceVariant.withOpacity(0.7),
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
                              color: colorScheme.primary.withOpacity(0.12),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.add_rounded,
                              color: AppThemeKit.rosePink, // brand accent kept
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Add photo',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // ── Main photo badge ──────────────────────────────────
                // ✅ STEP 8 — Surface-relative label, readable in both modes
                if (isMainPhoto && hasPhoto)
                  Positioned(
                    top: 10,
                    left: 10,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                        child: Container(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: colorScheme.surface.withOpacity(0.6),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Main photo',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSurface,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 0.2,
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // ── Remove button ─────────────────────────────────────
                // ✅ STEP 7 — Premium surface circle, no cheap white dot
                if (hasPhoto)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: GestureDetector(
                      onTap: () {
                        if (photoItem.isUploaded) {
                          unawaited(_removeUploadedPhoto(photoItem.index));
                        } else {
                          _removePhoto(
                            photoItem.index - _uploadedPhotoUrls.length,
                          );
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: colorScheme.surface.withOpacity(0.9),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colorScheme.outlineVariant,
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: colorScheme.shadow.withOpacity(0.15),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          color: colorScheme.onSurface, // matches surface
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
            final colorScheme = Theme.of(context).colorScheme;
            // ✅ STEP 9 — No more Colors.grey[]
            return Container(
              color: colorScheme.surfaceVariant,
              child: Icon(
                Icons.broken_image_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
            );
          },
        );
      } else if (photo.file != null) {
        return Image.file(photo.file!, fit: BoxFit.cover);
      }
    }
    // ✅ STEP 9 — No more Colors.grey[800]
    return ColoredBox(color: Theme.of(context).colorScheme.surfaceVariant);
  }
}

// ─── Helper classes — UNCHANGED ────────────────────────────────────────────────

class _PhotoItem {
  final String? url;
  final File? file;
  final bool isNetwork;

  _PhotoItem({this.url, this.file, this.isNetwork = false});
}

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