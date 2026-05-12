import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/navigation/app_navigator.dart';
import '../../../core/navigation/app_transitions.dart';
import '../screens/my_profile_preview_screen.dart';

class ProfileIdentityHeader extends StatefulWidget {
  const ProfileIdentityHeader({
    super.key,
    required this.userName,
    required this.photoUrls,
    required this.fallbackImageUrl,
    required this.onSettingsTap,
  });

  final String userName;
  final List<String> photoUrls;
  final String? fallbackImageUrl;
  final VoidCallback onSettingsTap;

  @override
  State<ProfileIdentityHeader> createState() => _ProfileIdentityHeaderState();
}

class _ProfileIdentityHeaderState extends State<ProfileIdentityHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breathController;
  late final Animation<double> _ringScale;
  late final Animation<double> _ringOpacity;
  late final Animation<double> _haloShift;

  @override
  void initState() {
    super.initState();
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat(reverse: true);

    _ringScale = Tween<double>(begin: 0.992, end: 1.03).animate(
      CurvedAnimation(parent: _breathController, curve: Curves.easeInOut),
    );
    _ringOpacity = Tween<double>(begin: 0.56, end: 0.94).animate(
      CurvedAnimation(parent: _breathController, curve: Curves.easeInOut),
    );
    _haloShift = Tween<double>(begin: -4, end: 4).animate(
      CurvedAnimation(parent: _breathController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _breathController.dispose();
    super.dispose();
  }

  String? get _primaryPhotoUrl {
    final cleanedPhotos = widget.photoUrls
        .map((url) => url.trim())
        .where((url) => url.isNotEmpty)
        .toList();
    if (cleanedPhotos.isNotEmpty) return cleanedPhotos.first;
    final fallback = widget.fallbackImageUrl?.trim() ?? '';
    return fallback.isNotEmpty ? fallback : null;
  }

  void _openPreview() {
    AppNavigator.pushRoute(
      context,
      AppTransitions.fadeSlide(const MyProfilePreviewScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final name = widget.userName.trim().isEmpty ? 'meU User' : widget.userName;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
        child: Column(
          children: [
            Row(
              children: [
                const Spacer(),
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: Colors.white.withValues(alpha: 0.08),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.22),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 22,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: IconButton(
                    onPressed: widget.onSettingsTap,
                    icon: const Icon(Icons.tune_rounded),
                    color: onSurface,
                    tooltip: 'Settings',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _openPreview,
              behavior: HitTestBehavior.opaque,
              child: AnimatedBuilder(
                animation: _breathController,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(0, _haloShift.value),
                    child: Transform.scale(
                      scale: _ringScale.value,
                      child: Container(
                        width: 154,
                        height: 154,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const SweepGradient(
                            colors: [
                              Color(0xFFFFAEC8),
                              Color(0xFFD9BEFF),
                              Color(0xFFFFE6C1),
                              Color(0xFFFFAEC8),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFFA6C4)
                                  .withValues(alpha: _ringOpacity.value * 0.5),
                              blurRadius: 30,
                              spreadRadius: 2,
                            ),
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: 26,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        child: child,
                      ),
                    ),
                  );
                },
                child: ClipOval(
                  child: _ProfileImage(photoUrl: _primaryPhotoUrl),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              name,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.35,
              ),
            ),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: _openPreview,
              child: Text(
                'View Profile',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: onSurface.withValues(alpha: 0.72),
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.28,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileImage extends StatelessWidget {
  const _ProfileImage({required this.photoUrl});

  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    if (photoUrl == null) {
      return _fallback(context);
    }

    return Image.network(
      photoUrl!,
      width: 144,
      height: 144,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _fallback(context),
    );
  }

  Widget _fallback(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 144,
      height: 144,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF6EAF6), Color(0xFFE7DBFA)],
        ),
      ),
      alignment: Alignment.center,
      child: ShaderMask(
        shaderCallback: (rect) => LinearGradient(
          colors: [
            theme.colorScheme.primary,
            const Color(0xFFD7A8FF),
          ],
          transform: const GradientRotation(math.pi / 5),
        ).createShader(rect),
        child: const Icon(
          Icons.person_rounded,
          size: 56,
          color: Colors.white,
        ),
      ),
    );
  }
}
