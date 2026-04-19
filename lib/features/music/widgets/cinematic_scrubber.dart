import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math';

class CinematicScrubber extends StatefulWidget {
  final Duration totalDuration;
  final int segmentDurationMs;
  final int startMs;
  final bool isPlaying;
  final Function(int) onChanged;

  const CinematicScrubber({
    super.key,
    required this.totalDuration,
    required this.segmentDurationMs,
    required this.startMs,
    required this.isPlaying,
    required this.onChanged,
  });

  @override
  State<CinematicScrubber> createState() => _CinematicScrubberState();
}

class _CinematicScrubberState extends State<CinematicScrubber>
    with TickerProviderStateMixin {
  late AnimationController _breathController;
  late AnimationController _dragController;
  late AnimationController _particleController;
  late Animation<double> _breathAnim;
  late Animation<double> _dragAnim;

  bool _isDragging = false;
  int _lastHapticMs = 0;

  final List<_Particle> _particles = [];
  final Random _rand = Random();

  @override
  void initState() {
    super.initState();

    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);

    _breathAnim = CurvedAnimation(
      parent: _breathController,
      curve: Curves.easeInOut,
    );

    _dragController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _dragAnim = CurvedAnimation(
      parent: _dragController,
      curve: Curves.easeOutCubic,
    );

    _particleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    _particleController.addListener(_tickParticles);
  }

  void _tickParticles() {
    if (!_isDragging && !widget.isPlaying) return;
    if (_rand.nextDouble() < 0.18) {
      _particles.add(_Particle(life: 1.0, dx: _rand.nextDouble() * 0.6 - 0.3, dy: -_rand.nextDouble()));
    }
    _particles.removeWhere((p) => p.life <= 0);
    for (final p in _particles) {
      p.life -= 0.028;
    }
  }

  @override
  void didUpdateWidget(covariant CinematicScrubber old) {
    super.didUpdateWidget(old);
    if (widget.isPlaying != old.isPlaying) {
      if (widget.isPlaying) {
        _breathController.repeat(reverse: true);
      }
    }
  }

  void _onDragStart(double dx, double width) {
    setState(() => _isDragging = true);
    _dragController.forward();
    HapticFeedback.lightImpact();
    _handleDrag(dx, width);
  }

  void _onDragUpdate(double dx, double width) {
    _handleDrag(dx, width);
  }

  void _onDragEnd() {
    setState(() => _isDragging = false);
    _dragController.reverse();
    HapticFeedback.lightImpact();
  }

  void _handleDrag(double dx, double width) {
    final totalMs = widget.totalDuration.inMilliseconds;
    final ratio = (dx / width).clamp(0.0, 1.0);
    final newStart = (ratio * totalMs).toInt();

    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastHapticMs > 85) {
      HapticFeedback.selectionClick();
      _lastHapticMs = now;
    }

    widget.onChanged(min(newStart, totalMs - widget.segmentDurationMs));
  }

  @override
  void dispose() {
    _breathController.dispose();
    _dragController.dispose();
    _particleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      final totalMs = widget.totalDuration.inMilliseconds;

      final startRatio = widget.startMs / totalMs;
      final segmentRatio = widget.segmentDurationMs / totalMs;

      final orbX = startRatio * width;
      final segmentWidth = segmentRatio * width;

      return GestureDetector(
        onHorizontalDragStart: (d) => _onDragStart(d.localPosition.dx, width),
        onHorizontalDragUpdate: (d) => _onDragUpdate(d.localPosition.dx, width),
        onHorizontalDragEnd: (_) => _onDragEnd(),
        child: SizedBox(
          height: 90,
          child: AnimatedBuilder(
            animation: Listenable.merge([_breathController, _dragController, _particleController]),
            builder: (context, _) {
              final breath = _breathAnim.value;
              final drag = _dragAnim.value;
              final isActive = _isDragging || widget.isPlaying;

              final orbRadius = 12.0 + drag * 3.0 + (widget.isPlaying ? breath * 2.5 : 0);
              final auraRadius = orbRadius * (2.8 + breath * 0.6 + drag * 1.2);
              final trailOpacity = isActive ? 0.85 + breath * 0.1 : 0.55 + breath * 0.08;

              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.centerLeft,
                children: [

                  // ── GUIDE TRACK ───────────────────────────────────────────
                  Center(
                    child: Container(
                      height: 2,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withOpacity(0.04),
                            Colors.white.withOpacity(0.09),
                            Colors.white.withOpacity(0.04),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // ── ENERGY TRAIL ──────────────────────────────────────────
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: orbX + orbRadius,
                    child: Center(
                      child: CustomPaint(
                        size: Size(orbX + orbRadius, 22),
                        painter: _TrailPainter(
                          width: orbX + orbRadius,
                          opacity: trailOpacity,
                          breath: breath,
                        ),
                      ),
                    ),
                  ),

                  // ── PARTICLES ─────────────────────────────────────────────
                  if (isActive)
                    Positioned(
                      left: orbX - 18,
                      top: 0,
                      bottom: 0,
                      width: 36,
                      child: CustomPaint(
                        painter: _ParticlePainter(particles: List.from(_particles)),
                      ),
                    ),

                  // ── OUTER AURA ────────────────────────────────────────────
                  Positioned(
                    left: orbX - auraRadius + orbRadius,
                    top: 45 - auraRadius,
                    child: Container(
                      width: auraRadius * 2,
                      height: auraRadius * 2,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            const Color(0xFFFF5F8F).withOpacity(
                              isActive ? 0.22 + breath * 0.08 : 0.10 + breath * 0.04,
                            ),
                            const Color(0xFFB57BFF).withOpacity(
                              isActive ? 0.14 + breath * 0.06 : 0.06 + breath * 0.02,
                            ),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.45, 1.0],
                        ),
                      ),
                    ),
                  ),

                  // ── ORB SHADOW HALO ───────────────────────────────────────
                  Positioned(
                    left: orbX - 20 + orbRadius,
                    top: 45 - 20,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFF5F8F).withOpacity(
                              isActive ? 0.55 + breath * 0.18 : 0.30 + breath * 0.10,
                            ),
                            blurRadius: isActive ? 28 + breath * 8 : 18,
                            spreadRadius: 0,
                          ),
                          BoxShadow(
                            color: const Color(0xFFB57BFF).withOpacity(
                              isActive ? 0.38 + breath * 0.10 : 0.18 + breath * 0.06,
                            ),
                            blurRadius: isActive ? 40 + breath * 10 : 24,
                            spreadRadius: -4,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ── MAIN ORB ──────────────────────────────────────────────
                  Positioned(
                    left: orbX,
                    top: 45 - orbRadius,
                    child: Container(
                      width: orbRadius * 2,
                      height: orbRadius * 2,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFFFF7AAE),
                            Color(0xFFD06FDE),
                            Color(0xFFB57BFF),
                            Color(0xFF8A5CFF),
                          ],
                          stops: [0.0, 0.32, 0.66, 1.0],
                        ),
                      ),
                      child: Stack(
                        children: [
                          // Inner highlight — top-left specular
                          Positioned(
                            top: orbRadius * 0.18,
                            left: orbRadius * 0.20,
                            child: Container(
                              width: orbRadius * 0.72,
                              height: orbRadius * 0.72,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    Colors.white.withOpacity(0.70),
                                    Colors.white.withOpacity(0.0),
                                  ],
                                  radius: 0.85,
                                ),
                              ),
                            ),
                          ),
                          // Rim light — bottom-right
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Colors.transparent,
                                    Colors.transparent,
                                    Colors.white.withOpacity(0.08),
                                  ],
                                  stops: const [0.0, 0.55, 1.0],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                ],
              );
            },
          ),
        ),
      );
    });
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TRAIL PAINTER
// ─────────────────────────────────────────────────────────────────────────────

class _TrailPainter extends CustomPainter {
  final double width;
  final double opacity;
  final double breath;

  _TrailPainter({
    required this.width,
    required this.opacity,
    required this.breath,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (width <= 0) return;

    final centerY = size.height / 2;
    final trackHeight = 5.0 + breath * 1.2;

    final rect = Rect.fromLTWH(0, centerY - trackHeight / 2, width, trackHeight);

    final paint = Paint()
      ..shader = LinearGradient(
        colors: [
          const Color(0xFFFF5F8F).withOpacity(0.0),
          const Color(0xFFD06FDE).withOpacity(opacity * 0.45),
          const Color(0xFFB57BFF).withOpacity(opacity * 0.75),
          const Color(0xFFFF5F8F).withOpacity(opacity),
        ],
        stops: const [0.0, 0.35, 0.70, 1.0],
      ).createShader(rect)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);

    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    canvas.drawRRect(rr, paint);

    // Fine inner core — brighter strip
    final corePaint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.white.withOpacity(0.0),
          Colors.white.withOpacity(opacity * 0.18),
          Colors.white.withOpacity(opacity * 0.32),
        ],
        stops: const [0.0, 0.60, 1.0],
      ).createShader(rect)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.0);

    final coreRect = Rect.fromLTWH(0, centerY - 1.2, width, 2.4);
    final coreRR = RRect.fromRectAndRadius(coreRect, const Radius.circular(4));
    canvas.drawRRect(coreRR, corePaint);
  }

  @override
  bool shouldRepaint(_TrailPainter old) =>
      old.width != width || old.opacity != opacity || old.breath != breath;
}

// ─────────────────────────────────────────────────────────────────────────────
// PARTICLE SYSTEM
// ─────────────────────────────────────────────────────────────────────────────

class _Particle {
  double life;
  double dx;
  double dy;
  _Particle({required this.life, required this.dx, required this.dy});
}

class _ParticlePainter extends CustomPainter {
  final List<_Particle> particles;
  _ParticlePainter({required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    for (final p in particles) {
      final t = 1.0 - p.life;
      final px = cx + p.dx * 18 * t;
      final py = cy + p.dy * 22 * t;
      final radius = 1.8 * p.life;
      final opacity = p.life * p.life * 0.75;

      final paint = Paint()
        ..color = Color.lerp(
          const Color(0xFFFF5F8F),
          const Color(0xFFB57BFF),
          t,
        )!.withOpacity(opacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);

      canvas.drawCircle(Offset(px, py), radius.clamp(0.2, 3.0), paint);
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter old) => true;
}