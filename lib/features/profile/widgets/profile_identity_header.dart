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
    with TickerProviderStateMixin {
  late final AnimationController _breathController;
  late final AnimationController _auraController;
  late final Animation<double> _ringScale;
  late final Animation<double> _ringOpacity;
  late final Animation<double> _haloShift;
  late final Animation<double> _auraRotation;

  @override
  void initState() {
    super.initState();
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3800),
    )..repeat(reverse: true);

    _auraController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 9000),
    )..repeat();

    _ringScale = Tween<double>(begin: 0.988, end: 1.018).animate(
      CurvedAnimation(parent: _breathController, curve: Curves.easeInOut),
    );
    _ringOpacity = Tween<double>(begin: 0.52, end: 0.92).animate(
      CurvedAnimation(parent: _breathController, curve: Curves.easeInOut),
    );
    _haloShift = Tween<double>(begin: -3, end: 3).animate(
      CurvedAnimation(parent: _breathController, curve: Curves.easeInOut),
    );
    _auraRotation = Tween<double>(begin: 0, end: 2 * math.pi).animate(
      CurvedAnimation(parent: _auraController, curve: Curves.linear),
    );
  }

  @override
  void dispose() {
    _breathController.dispose();
    _auraController.dispose();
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
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final name = widget.userName.trim().isEmpty ? 'meU User' : widget.userName;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
        child: Column(
          children: [
            // ── Floating settings button ──
            Align(
              alignment: Alignment.centerRight,
              child: _GlassIconButton(
                icon: Icons.tune_rounded,
                onTap: widget.onSettingsTap,
                isDark: isDark,
              ),
            ),

            const SizedBox(height: 20),

            // ── Hero avatar ──
            GestureDetector(
              onTap: _openPreview,
              behavior: HitTestBehavior.opaque,
              child: AnimatedBuilder(
                animation: Listenable.merge([_breathController, _auraController]),
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(0, _haloShift.value),
                    child: Transform.scale(
                      scale: _ringScale.value,
                      child: SizedBox(
                        width: 172,
                        height: 172,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Outer aura bloom
                            Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFFF9DC4)
                                          .withValues(alpha: _ringOpacity.value * 0.38),
                                      blurRadius: 44,
                                      spreadRadius: 10,
                                    ),
                                    BoxShadow(
                                      color: const Color(0xFFD4AAFF)
                                          .withValues(alpha: _ringOpacity.value * 0.28),
                                      blurRadius: 60,
                                      spreadRadius: 4,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            // Animated gradient ring
                            CustomPaint(
                              size: const Size(172, 172),
                              painter: _AuraRingPainter(
                                rotation: _auraRotation.value,
                                opacity: _ringOpacity.value,
                              ),
                            ),
                            // Inner avatar
                            ClipOval(
                              child: SizedBox(
                                width: 154,
                                height: 154,
                                child: _ProfileImage(photoUrl: _primaryPhotoUrl),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 20),

            // ── Name ──
            Text(
              name,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                height: 1.1,
              ),
            ),

            const SizedBox(height: 6),

            // ── View profile link ──
            GestureDetector(
              onTap: _openPreview,
              child: Text(
                'View Profile',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: onSurface.withValues(alpha: 0.48),
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                ),
              ),
            ),

            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

// ── Aura ring painter ────────────────────────────────────────────────────────

class _AuraRingPainter extends CustomPainter {
  const _AuraRingPainter({required this.rotation, required this.opacity});

  final double rotation;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 1;

    final rect = Rect.fromCircle(center: center, radius: radius);

    final paint = Paint()
      ..shader = SweepGradient(
        colors: [
          const Color(0xFFFFAEC8).withValues(alpha: opacity * 0.9),
          const Color(0xFFD9BEFF).withValues(alpha: opacity * 0.7),
          const Color(0xFFFFE6C1).withValues(alpha: opacity * 0.6),
          const Color(0xFFFF9DC4).withValues(alpha: opacity * 0.8),
          const Color(0xFFFFAEC8).withValues(alpha: opacity * 0.9),
        ],
        transform: GradientRotation(rotation),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(_AuraRingPainter old) =>
      old.rotation != rotation || old.opacity != opacity;
}

// ── Glass icon button ────────────────────────────────────────────────────────

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.icon,
    required this.onTap,
    required this.isDark,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: isDark
              ? Colors.white.withValues(alpha: 0.07)
              : Colors.white.withValues(alpha: 0.72),
          border: Border.all(
            color: Colors.white.withValues(alpha: isDark ? 0.14 : 0.9),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.07),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(
          icon,
          size: 20,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.78),
        ),
      ),
    );
  }
}

// ── Profile image ─────────────────────────────────────────────────────────────

class _ProfileImage extends StatelessWidget {
  const _ProfileImage({required this.photoUrl});

  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    if (photoUrl == null) return _fallback(context);

    return Image.network(
      photoUrl!,
      width: 154,
      height: 154,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _fallback(context),
    );
  }

  Widget _fallback(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 154,
      height: 154,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF8EEF8), Color(0xFFECDEFA)],
        ),
      ),
      alignment: Alignment.center,
      child: ShaderMask(
        shaderCallback: (rect) => const LinearGradient(
          colors: [Color(0xFFFFAEC8), Color(0xFFD4AAFF)],
          transform: GradientRotation(math.pi / 4),
        ).createShader(rect),
        child: const Icon(Icons.person_rounded, size: 58, color: Colors.white),
      ),
    );
  }
}
