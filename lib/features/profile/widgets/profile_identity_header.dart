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
  late final AnimationController _rotateController;
  late final Animation<double> _scale;
  late final Animation<double> _glowOpacity;
  late final Animation<double> _floatY;
  late final Animation<double> _rotation;
  late final Animation<double> _sparkleOpacity;

  @override
  void initState() {
    super.initState();
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat(reverse: true);

    _rotateController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 10000),
    )..repeat();

    _scale = Tween<double>(begin: 0.987, end: 1.013).animate(
      CurvedAnimation(parent: _breathController, curve: Curves.easeInOut),
    );
    _glowOpacity = Tween<double>(begin: 0.55, end: 1.0).animate(
      CurvedAnimation(parent: _breathController, curve: Curves.easeInOut),
    );
    _floatY = Tween<double>(begin: -2.5, end: 2.5).animate(
      CurvedAnimation(parent: _breathController, curve: Curves.easeInOut),
    );
    _rotation = Tween<double>(begin: 0, end: 2 * math.pi).animate(
      CurvedAnimation(parent: _rotateController, curve: Curves.linear),
    );
    _sparkleOpacity = Tween<double>(begin: 0.40, end: 1.0).animate(
      CurvedAnimation(parent: _breathController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _breathController.dispose();
    _rotateController.dispose();
    super.dispose();
  }

  String? get _primaryPhotoUrl {
    final cleaned = widget.photoUrls
        .map((u) => u.trim())
        .where((u) => u.isNotEmpty)
        .toList();
    if (cleaned.isNotEmpty) return cleaned.first;
    final fb = widget.fallbackImageUrl?.trim() ?? '';
    return fb.isNotEmpty ? fb : null;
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
    final name = widget.userName.trim().isEmpty ? 'meU User' : widget.userName;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Column(
          children: [
            // ── Settings button ──
            Align(
              alignment: Alignment.centerRight,
              child: _SettingsButton(onTap: widget.onSettingsTap),
            ),

            const SizedBox(height: 16),

            // ── Animated avatar ──
            GestureDetector(
              onTap: _openPreview,
              behavior: HitTestBehavior.opaque,
              child: AnimatedBuilder(
                animation:
                    Listenable.merge([_breathController, _rotateController]),
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(0, _floatY.value),
                    child: Transform.scale(
                      scale: _scale.value,
                      child: SizedBox(
                        width: 210,
                        height: 210,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // ── Sparkle: top-left ──
                            Positioned(
                              top: 20,
                              left: 20,
                              child: _Sparkle(
                                size: 16,
                                opacity: _sparkleOpacity.value,
                              ),
                            ),
                            // ── Sparkle: top-right ──
                            Positioned(
                              top: 10,
                              right: 30,
                              child: _Sparkle(
                                size: 11,
                                opacity: _sparkleOpacity.value * 0.65,
                              ),
                            ),
                            // ── Sparkle: bottom-left ──
                            Positioned(
                              bottom: 16,
                              left: 28,
                              child: _Sparkle(
                                size: 11,
                                opacity: _sparkleOpacity.value * 0.65,
                              ),
                            ),
                            // ── Sparkle: bottom-right ──
                            Positioned(
                              bottom: 22,
                              right: 20,
                              child: _Sparkle(
                                size: 16,
                                opacity: _sparkleOpacity.value,
                              ),
                            ),

                            // ── Soft glow bloom ──
                            Container(
                              width: 186,
                              height: 186,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFFF9DC4).withValues(
                                        alpha: 0.18),
                                    blurRadius: 38,
                                    spreadRadius: 12,
                                  ),
                                  BoxShadow(
                                    color: const Color(0xFFBBA8FF).withValues(
                                        alpha: 0.12),
                                    blurRadius: 50,
                                    spreadRadius: 4,
                                  ),
                                ],
                              ),
                            ),

                            // ── Animated gradient ring ──
                            CustomPaint(
                              size: const Size(186, 186),
                              painter: _RingPainter(
                                rotation: _rotation.value,
                                opacity: _glowOpacity.value,
                              ),
                            ),

                            // ── Profile photo ──
                            ClipOval(
                              child: SizedBox(
                                width: 168,
                                height: 168,
                                child: _Photo(url: _primaryPhotoUrl),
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

            // ── Name + verified badge ──
            GestureDetector(
              onTap: _openPreview,
              behavior: HitTestBehavior.opaque,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                        color: Theme.of(context).colorScheme.onSurface,
                        height: 1.0,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFF4B7BFF),
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 15,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 7),

            // ── View Profile ──
            GestureDetector(
              onTap: _openPreview,
              child: Text(
                'View Profile',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 4-point sparkle ───────────────────────────────────────────────────────────

class _Sparkle extends StatelessWidget {
  const _Sparkle({required this.size, required this.opacity});
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: CustomPaint(
        size: Size(size, size),
        painter: _SparklePainter(),
      ),
    );
  }
}

class _SparklePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final mainPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFFADD4), Color(0xFFBBA8FF)],
      ).createShader(rect)
      ..strokeWidth = size.width * 0.14
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width / 2;

    // Vertical & horizontal arms
    canvas.drawLine(Offset(cx, cy - r), Offset(cx, cy + r), mainPaint);
    canvas.drawLine(Offset(cx - r, cy), Offset(cx + r, cy), mainPaint);

    // Diagonal shorter arms
    final dr = r * 0.52;
    final diagPaint = Paint()
      ..color = const Color(0xFFCEB0FF).withValues(alpha: 0.55)
      ..strokeWidth = size.width * 0.09
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
        Offset(cx - dr, cy - dr), Offset(cx + dr, cy + dr), diagPaint);
    canvas.drawLine(
        Offset(cx + dr, cy - dr), Offset(cx - dr, cy + dr), diagPaint);
  }

  @override
  bool shouldRepaint(_SparklePainter old) => false;
}

// ── Gradient ring ─────────────────────────────────────────────────────────────

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.rotation, required this.opacity});
  final double rotation;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 2.0;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = SweepGradient(
          colors: [
            const Color(0xFFFFADD4).withValues(alpha: opacity),
            const Color(0xFFDDBEFF).withValues(alpha: opacity * 0.75),
            const Color(0xFFFFCDE6).withValues(alpha: opacity * 0.90),
            const Color(0xFFFFADD4).withValues(alpha: opacity),
          ],
          transform: GradientRotation(rotation),
        ).createShader(Rect.fromCircle(center: c, radius: r))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.rotation != rotation || old.opacity != opacity;
}

// ── Settings button ───────────────────────────────────────────────────────────

class _SettingsButton extends StatelessWidget {
  const _SettingsButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.09),
              blurRadius: 18,
              offset: const Offset(0, 5),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: const Icon(
          Icons.settings_outlined,
          size: 20,
          color: Color(0xFF5C5C7A),
        ),
      ),
    );
  }
}

// ── Profile photo ─────────────────────────────────────────────────────────────

class _Photo extends StatelessWidget {
  const _Photo({required this.url});
  final String? url;

  @override
  Widget build(BuildContext context) {
    if (url != null) {
      return Image.network(
        url!,
        width: 168,
        height: 168,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallback(context),
      );
    }
    return _fallback(context);
  }

  Widget _fallback(BuildContext context) {
    return Container(
      width: 168,
      height: 168,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF8EEF8), Color(0xFFECDEFA)],
        ),
      ),
      alignment: Alignment.center,
      child: ShaderMask(
        shaderCallback: (r) => const LinearGradient(
          colors: [Color(0xFFFFADD4), Color(0xFFD4AAFF)],
          transform: GradientRotation(math.pi / 4),
        ).createShader(r),
        child: const Icon(Icons.person_rounded, size: 64, color: Colors.white),
      ),
    );
  }
}