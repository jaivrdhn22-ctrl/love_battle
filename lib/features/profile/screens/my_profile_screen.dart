import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/navigation/app_transitions.dart';
import '../../../core/data/dummy_data.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/state/user_state.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/amor_loader.dart';
import '../../../shared/widgets/profile_music_card.dart';
import '../../../features/music/screens/music_picker_screen.dart';
import 'my_profile_preview_screen.dart';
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

class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key});

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen>
    with TickerProviderStateMixin {
  // ── Profile State ──────────────────────────
  late AmityProfile _profile;
  late AmityProfile _originalProfile;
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

  // ── Edit Mode ─────────────────────────────
  bool _isEditMode = false;

  // ── Animation Controllers ─────────────────
  late AnimationController _entranceController;
  late AnimationController _editModeController;
  late AnimationController _headerParallaxController;

  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _editFadeAnimation;
  late Animation<Offset> _editSlideAnimation;

  // ── Scroll ────────────────────────────────
  final ScrollController _scrollController = ScrollController();
  double _scrollOffset = 0.0;

  // ── Has Changes ───────────────────────────
  bool get _hasChanges {
    final cleanedPhotos =
        _photos.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final originalPhotos = _originalProfile.photos
        .where((p) => p.trim().isNotEmpty)
        .toList();
    final sortedSelected = _selectedInterests.toList()..sort();
    final sortedOriginal = _originalProfile.interests.toList()..sort();
    return _nameController.text.trim() != _originalProfile.name ||
        _branchController.text.trim() != _originalProfile.branch ||
        _yearController.text.trim() != _originalProfile.year ||
        _bioController.text.trim() != _originalProfile.bio ||
        cleanedPhotos.join(',') != originalPhotos.join(',') ||
        sortedSelected.join(',') != sortedOriginal.join(',');
  }

  @override
  void initState() {
    super.initState();
    _profile = userProfileNotifier.value;
    _originalProfile = _profile;
    _nameController = TextEditingController(text: _profile.name);
    _branchController = TextEditingController(text: _profile.branch);
    _yearController = TextEditingController(text: _profile.year);
    _bioController = TextEditingController(text: _profile.bio);
    _selectedInterests = {..._profile.interests};
    _photos = [..._profile.photos.where((p) => p.trim().isNotEmpty)];
    if (_photos.isEmpty) _photos.add('');

    // Entrance animation
    _entranceController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _entranceController, curve: Curves.easeOut),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.03),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _entranceController, curve: Curves.easeOut),
    );

    // Edit mode animation
    _editModeController = AnimationController(
      duration: const Duration(milliseconds: 350),
      vsync: this,
    );
    _editFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _editModeController, curve: Curves.easeOut),
    );
    _editSlideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _editModeController, curve: Curves.easeOut),
    );

    // Parallax
    _headerParallaxController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _scrollController.addListener(() {
      setState(() {
        _scrollOffset = _scrollController.offset.clamp(0.0, 200.0);
      });
    });

    _entranceController.forward();
    userProfileNotifier.addListener(_onProfileChanged);
  }

  void _onProfileChanged() {
    if (!mounted) return;
    final updatedProfile = userProfileNotifier.value;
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
        if (_nameController.text == _profile.name ||
            _nameController.text.isEmpty) {
          _nameController.text = updatedProfile.name;
        }
        if (_branchController.text == _profile.branch ||
            _branchController.text.isEmpty) {
          _branchController.text = updatedProfile.branch;
        }
        if (_yearController.text == _profile.year ||
            _yearController.text.isEmpty) {
          _yearController.text = updatedProfile.year;
        }
        if (_bioController.text == _profile.bio ||
            _bioController.text.isEmpty) {
          _bioController.text = updatedProfile.bio;
        }
        final newPhotos =
            [...updatedProfile.photos.where((p) => p.trim().isNotEmpty)];
        if (newPhotos.isNotEmpty) {
          _photos.clear();
          _photos.addAll(newPhotos);
          if (_photos.isEmpty) _photos.add('');
          _activePhotoIndex =
              _activePhotoIndex.clamp(0, _photos.length - 1);
        }
        _selectedInterests.clear();
        _selectedInterests.addAll(updatedProfile.interests);
      });
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _editModeController.dispose();
    _headerParallaxController.dispose();
    _scrollController.dispose();
    userProfileNotifier.removeListener(_onProfileChanged);
    _nameController.dispose();
    _branchController.dispose();
    _yearController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  // ── Interactions ──────────────────────────

  void _toggleEditMode() {
    HapticFeedback.lightImpact();
    setState(() => _isEditMode = !_isEditMode);
    if (_isEditMode) {
      _editModeController.forward(from: 0);
    } else {
      _editModeController.reverse();
    }
  }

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

      final existingUserData = await _userService.getCurrentUserData();
      final gender = currentGender.isNotEmpty
          ? currentGender
          : (existingUserData?['gender']?.toString() ?? 'female');
      final interestedIn = existingUserData?['interestedIn']?.toString() ??
          (gender.toLowerCase() == 'female' ? 'male' : 'female');
      final campus = existingUserData?['campus']?.toString() ?? '';
      final email =
          user.email ?? existingUserData?['email']?.toString() ?? '';
      final phone =
          user.phoneNumber ?? existingUserData?['phone']?.toString() ?? '';
      final photoUrl = cleanedPhotos.isNotEmpty
          ? cleanedPhotos.first
          : (existingUserData?['photoUrl']?.toString() ??
              existingUserData?['profilePhotoUrl']?.toString() ??
              '');

      await _userService.saveUserProfile(
        uid: FirebaseAuth.instance.currentUser!.uid,
        name: name,
        email: email,
        phone: phone,
        gender: gender,
        interestedIn: interestedIn,
        campus: campus,
        course: branch,
        year: year,
        bio: bio,
        interests: interests,
        photoUrl: photoUrl,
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

      // Exit edit mode on save
      setState(() {
        _isEditMode = false;
        _originalProfile = updated;
      });
      _editModeController.reverse();

      HapticFeedback.heavyImpact();
      if (mounted) {
        AppNavigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving profile: ${e.toString()}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
        setState(() => _isSaving = false);
      }
    }
  }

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
          setState(() => _profile = updatedProfile);
        }
      }
    } catch (_) {}
  }

  // ─────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: _buildAppBar(context),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: SlideTransition(
          position: _slideAnimation,
          child: Stack(
            children: [
              Column(
                children: [
                  Expanded(
                    child: CustomScrollView(
                      controller: _scrollController,
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildCinematicHeader(context),
                              _buildInfoSection(context),
                              _buildBioSection(context),
                              _buildMusicSection(context),
                              _buildInterestsSection(context),
                              SizedBox(
                                height: (_isEditMode && _hasChanges) ? 100 : 20,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _buildStickySaveButton(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // APP BAR
  // ─────────────────────────────────────────────

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(0),
      child: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
    );
  }

  // ─────────────────────────────────────────────
  // CINEMATIC HEADER
  // ─────────────────────────────────────────────

  Widget _buildCinematicHeader(BuildContext context) {
    final parallaxShift = _scrollOffset * 0.35;
    final String? primaryPhotoUrl =
        _photos.isNotEmpty && _photos.first.trim().isNotEmpty
            ? _photos.first
            : null;

    return Container(
      width: double.infinity,
      height: MediaQuery.of(context).size.height * 0.62,
      child: Stack(
        children: [
          // ── Primary photo with parallax ────
          Positioned(
            top: -parallaxShift,
            left: 0,
            right: 0,
            bottom: 0,
            child: primaryPhotoUrl == null
                ? _buildEmptyPhotoSlot()
                : _buildPhotoSlot(primaryPhotoUrl, context),
          ),

          // ── Bottom cinematic gradient ────
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.0, 0.35, 0.65, 1.0],
                  colors: [
                    Color(0x00000000),
                    Color(0x00000000),
                    Color(0x66000000),
                    Color(0xCC000000),
                  ],
                ),
              ),
            ),
          ),

          // ── Top safe area gradient (for status bar) ────
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.0, 0.15],
                  colors: [
                    Color(0x55000000),
                    Color(0x00000000),
                  ],
                ),
              ),
            ),
          ),

          // ── Back button ────
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: 16,
            child: _GlassButton(
              icon: Icons.arrow_back_ios_new_rounded,
              onTap: () => AppNavigator.pop(context),
            ),
          ),

          // ── Settings button ────
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            right: 16,
            child: _GlassButton(
              icon: Icons.settings_rounded,
              onTap: () =>
                  AppNavigator.pushNamed(context, AppRoutes.settings),
            ),
          ),

          // ── Name + info overlay ────
          Positioned(
            bottom: 28,
            left: 24,
            right: 80,
            child: _buildHeaderNameOverlay(context),
          ),

          Positioned(
            right: 18,
            bottom: 18,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: 1.0,
                duration: Duration(milliseconds: 300),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Tap to view profile',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.75),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.15,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // ── Preview tap zone ────
          Positioned(
            top: MediaQuery.of(context).size.height * 0.15,
            left: 0,
            right: 0,
            bottom: 80,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => AppNavigator.pushRoute(
                context,
                AppTransitions.fadeSlide(const MyProfilePreviewScreen()),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPhotoSlot() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEEE0F0), Color(0xFFD8C8E8)],
        ),
      ),
      child: const Center(
        child: Icon(Icons.person_rounded, size: 80, color: Color(0xFFBBAACC)),
      ),
    );
  }

  Widget _buildPhotoSlot(String url, BuildContext context) {
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFEEE0F0), Color(0xFFD8C8E8)],
          ),
        ),
        child: const Center(
          child: Icon(Icons.broken_image_rounded,
              size: 56, color: Color(0xFFBBAACC)),
        ),
      ),
    );
  }

  Widget _buildHeaderNameOverlay(BuildContext context) {
    final name = _isEditMode
        ? (_nameController.text.trim().isEmpty ? _profile.name : _nameController.text.trim())
        : _profile.name;
    final branch = _isEditMode
        ? (_branchController.text.trim().isEmpty ? _profile.branch : _branchController.text.trim())
        : _profile.branch;
    final year = _isEditMode
        ? (_yearController.text.trim().isEmpty ? _profile.year : _yearController.text.trim())
        : _profile.year;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          name,
          style: const TextStyle(
            fontFamily: 'serif',
            fontSize: 34,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.5,
            shadows: [
              Shadow(
                blurRadius: 20,
                color: Color(0x99000000),
                offset: Offset(0, 2),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            const Icon(Icons.school_rounded, color: Colors.white70, size: 15),
            const SizedBox(width: 5),
            Text(
              '$branch • $year',
              style: const TextStyle(
                fontSize: 15,
                color: Colors.white70,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────
  // INFO SECTION
  // ─────────────────────────────────────────────

  Widget _buildInfoSection(BuildContext context) {
    return _SectionCard(
      margin: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            icon: Icons.person_outline_rounded,
            label: 'Basic Info',
            trailing: _EditToggleButton(
              isEditMode: _isEditMode,
              onTap: _toggleEditMode,
            ),
          ),
          const SizedBox(height: 16),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 300),
            crossFadeState: _isEditMode
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: _buildInfoViewMode(),
            secondChild: _buildInfoEditMode(context),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoViewMode() {
    return Column(
      children: [
        _InfoRow(
          icon: Icons.badge_outlined,
          label: 'Name',
          value: _profile.name,
        ),
        _InfoDivider(),
        _InfoRow(
          icon: Icons.account_balance_outlined,
          label: 'Branch',
          value: _profile.branch,
        ),
        _InfoDivider(),
        _InfoRow(
          icon: Icons.calendar_today_outlined,
          label: 'Year',
          value: _profile.year,
        ),
      ],
    );
  }

  Widget _buildInfoEditMode(BuildContext context) {
    return FadeTransition(
      opacity: _editFadeAnimation,
      child: SlideTransition(
        position: _editSlideAnimation,
        child: Column(
          children: [
            _PremiumTextField(
              controller: _nameController,
              label: 'Name',
              icon: Icons.badge_outlined,
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            _PremiumTextField(
              controller: _branchController,
              label: 'Branch',
              icon: Icons.account_balance_outlined,
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            _PremiumTextField(
              controller: _yearController,
              label: 'Year',
              icon: Icons.calendar_today_outlined,
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // BIO SECTION
  // ─────────────────────────────────────────────

  Widget _buildBioSection(BuildContext context) {
    return _SectionCard(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            icon: Icons.auto_awesome_outlined,
            label: 'About Me',
          ),
          const SizedBox(height: 16),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 300),
            crossFadeState: _isEditMode
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: _buildBioViewMode(),
            secondChild: _buildBioEditMode(),
          ),
        ],
      ),
    );
  }

  Widget _buildBioViewMode() {
    final bio = _profile.bio.trim();
    if (bio.isEmpty) {
      return GestureDetector(
        onTap: _toggleEditMode,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
          decoration: BoxDecoration(
            color: _kPinkSoft,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: _kPink.withOpacity(0.2), width: 1.2),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.edit_note_rounded,
                  color: _kPink.withOpacity(0.6), size: 20),
              const SizedBox(width: 8),
              Text(
                'Tap to add your bio…',
                style: TextStyle(
                  color: _kPink.withOpacity(0.7),
                  fontSize: 15,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Text(
      bio,
      style: TextStyle(
        fontSize: 16,
        color: context.colors.textPrimary,
        height: 1.6,
        letterSpacing: 0.1,
        fontWeight: FontWeight.w400,
      ),
    );
  }

  Widget _buildBioEditMode() {
    return FadeTransition(
      opacity: _editFadeAnimation,
      child: SlideTransition(
        position: _editSlideAnimation,
        child: TextField(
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
      ),
    );
  }

  // ─────────────────────────────────────────────
  // MUSIC SECTION
  // ─────────────────────────────────────────────

  Widget _buildMusicSection(BuildContext context) {
    final hasMusic = _profile.music != null;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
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

  Widget _buildInterestsSection(BuildContext context) {
    return _SectionCard(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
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
              if (_isEditMode)
                GestureDetector(
                  onTap: _addCustomInterest,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: _kPinkSoft,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: _kPink.withOpacity(0.3), width: 1),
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
                (interest) => _InterestChip(
                  label: interest,
                  isSelected: _selectedInterests.contains(interest),
                  onTap: _isEditMode
                      ? () => _toggleInterest(interest)
                      : null,
                ),
              ),
              ..._selectedInterests
                  .where((i) => !kInterestOptions.contains(i))
                  .map(
                    (interest) => _InterestChip(
                      label: interest,
                      isSelected: true,
                      isCustom: true,
                      onTap: _isEditMode
                          ? () => _toggleInterest(interest)
                          : null,
                    ),
                  ),
            ],
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // STICKY SAVE BUTTON
  // ─────────────────────────────────────────────

  Widget _buildStickySaveButton(BuildContext context) {
    final shouldShow = _isEditMode && _hasChanges;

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
              child: _SaveButton(
                isSaving: _isSaving,
                hasChanges: _hasChanges,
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

/// Glass-morphism circular button for app bar actions
class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.22),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: Colors.white.withOpacity(0.35), width: 1),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }
}

/// Animated edit/done toggle button
class _EditToggleButton extends StatefulWidget {
  const _EditToggleButton(
      {required this.isEditMode, required this.onTap});
  final bool isEditMode;
  final VoidCallback onTap;

  @override
  State<_EditToggleButton> createState() => _EditToggleButtonState();
}

class _EditToggleButtonState extends State<_EditToggleButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        duration: const Duration(milliseconds: 120), vsync: this);
    _scale = Tween(begin: 1.0, end: 0.92)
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
      onTapDown: (_) => _ctrl.forward(),
      onTapUp: (_) {
        _ctrl.reverse();
        widget.onTap();
      },
      onTapCancel: () => _ctrl.reverse(),
      child: ScaleTransition(
        scale: _scale,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: widget.isEditMode
                    ? Colors.white.withOpacity(0.92)
                    : Colors.white.withOpacity(0.22),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: widget.isEditMode
                      ? _kPink.withOpacity(0.4)
                      : Colors.white.withOpacity(0.35),
                  width: 1.2,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    widget.isEditMode
                        ? Icons.close_rounded
                        : Icons.edit_rounded,
                    size: 16,
                    color: widget.isEditMode ? _kPink : Colors.white,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    widget.isEditMode ? 'Cancel' : 'Edit',
                    style: TextStyle(
                      color: widget.isEditMode ? _kPink : Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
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
}

/// Rounded card container for sections
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child, this.margin});
  final Widget child;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin ?? EdgeInsets.zero,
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

/// Section heading with icon
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(
      {required this.icon, required this.label, this.trailing});
  final IconData icon;
  final String label;
  final Widget? trailing;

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
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: context.colors.textPrimary,
              letterSpacing: -0.2,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Info row for view mode (icon + label + value)
class _InfoRow extends StatelessWidget {
  const _InfoRow(
      {required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _kPinkSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: _kPink, size: 18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: context.colors.textSecondary.withOpacity(0.6),
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value.isEmpty ? '—' : value,
                  style: TextStyle(
                    fontSize: 15,
                    color: value.isEmpty
                        ? context.colors.textSecondary.withOpacity(0.6)
                        : context.colors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      color: context.colors.border,
      indent: 52,
    );
  }
}

/// Premium styled text field
class _PremiumTextField extends StatelessWidget {
  const _PremiumTextField({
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

/// Animated interest chip
class _InterestChip extends StatefulWidget {
  const _InterestChip({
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
  State<_InterestChip> createState() => _InterestChipState();
}

class _InterestChipState extends State<_InterestChip>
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
          padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            gradient: widget.isSelected
                ? const LinearGradient(
                    colors: [_kPinkLight, _kPink],
                  )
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

/// Premium save button with shimmer and haptics
class _SaveButton extends StatefulWidget {
  const _SaveButton({
    required this.isSaving,
    required this.hasChanges,
    required this.onTap,
  });

  final bool isSaving;
  final bool hasChanges;
  final VoidCallback onTap;

  @override
  State<_SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends State<_SaveButton>
    with TickerProviderStateMixin {
  late AnimationController _pressCtrl;
  late AnimationController _shimmerCtrl;
  late Animation<double> _scaleAnim;
  late Animation<double> _shimmerAnim;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
        duration: const Duration(milliseconds: 130), vsync: this);
    _scaleAnim = Tween(begin: 1.0, end: 0.97)
        .animate(CurvedAnimation(parent: _pressCtrl, curve: Curves.easeOut));

    _shimmerCtrl = AnimationController(
      duration: const Duration(milliseconds: 1600),
      vsync: this,
    )..repeat();
    _shimmerAnim = Tween(begin: -1.5, end: 2.5).animate(
      CurvedAnimation(parent: _shimmerCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    _shimmerCtrl.dispose();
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
              // Shimmer overlay
              if (isActive)
                AnimatedBuilder(
                  animation: _shimmerAnim,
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
                              (_shimmerAnim.value - 0.4).clamp(0.0, 1.0),
                              _shimmerAnim.value.clamp(0.0, 1.0),
                              (_shimmerAnim.value + 0.4).clamp(0.0, 1.0),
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

              // Button content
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
