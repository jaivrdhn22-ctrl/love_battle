import 'package:flutter/material.dart';

import '../../premium/services/premium_service.dart';

class PremiumSplitSection extends StatefulWidget {
  const PremiumSplitSection({
    super.key,
    this.onMeUPlusTap,
    this.onExclusiveTap,
  });

  final VoidCallback? onMeUPlusTap;
  final VoidCallback? onExclusiveTap;

  @override
  State<PremiumSplitSection> createState() => _PremiumSplitSectionState();
}

class _PremiumSplitSectionState extends State<PremiumSplitSection> {
  late bool _isPremium;
  late int _guessesLeft;
  late int _sparksLeft;
  late int _boostsLeft;

  @override
  void initState() {
    super.initState();
    _syncPremiumState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPremiumState();
  }

  void _syncPremiumState() {
    _isPremium = PremiumService.instance.isPremium;
    _guessesLeft = PremiumService.instance.soulmateGuessesLeft;
    _sparksLeft = PremiumService.instance.sparksLeft;
    _boostsLeft = PremiumService.instance.boostsLeft;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFBBA8FF).withValues(alpha: 0.10),
            blurRadius: 24,
            spreadRadius: 0,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Header: badge + headline + diamond ──
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left: label + headline + subtitle
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Crown badge
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('👑',
                              style: TextStyle(fontSize: 13)),
                          const SizedBox(width: 5),
                          Text(
                            _isPremium ? 'Premium Active' : 'Premium',
                            style: const TextStyle(
                              color: Color(0xFFFF6CA3),
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),

                      // Headline
                      Text(
                        _isPremium
                            ? 'Your premium\nsuite is active.'
                            : 'Elevate your\nexperience',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 22,
                          letterSpacing: -0.6,
                          height: 1.15,
                          color: const Color(0xFF1A1A2E),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Subtitle
                      Text(
                        _isPremium
                            ? 'Your elevated tools\nare active and ready.'
                            : 'Unlock premium features and\nget more from every connection.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF9E9EA8),
                          height: 1.45,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 6),

                // Right: Diamond
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: _DiamondIllustration(),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // ── Divider ──
            Container(
              height: 1,
              color: const Color(0xFFF2F2F8),
            ),

            const SizedBox(height: 16),

            // ── Two-column feature section ──
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // meU+ column
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: widget.onMeUPlusTap,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'meU+',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: const Color(0xFF8B5CF6),
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: Color(0xFF8B5CF6),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 13),

                      _FeatureRow(
                        emoji: '💜',
                        label: _isPremium
                            ? '$_guessesLeft Guesses'
                            : '5 Guesses',
                      ),
                      const SizedBox(height: 10),
                      _FeatureRow(
                        emoji: '⚡',
                        label: _isPremium
                            ? '$_sparksLeft Sparks'
                            : '10 Sparks',
                      ),
                      const SizedBox(height: 10),
                      _FeatureRow(
                        emoji: '🚀',
                        label: _isPremium
                            ? '$_boostsLeft Boosts'
                            : '3 Boosts',
                      ),
                    ],
                  ),
                ),

                // Vertical divider
                Container(
                  width: 1,
                  height: 106,
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  color: const Color(0xFFF2F2F8),
                ),

                // meU Exclusive column
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: widget.onExclusiveTap,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'meU Exclusive',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: const Color(0xFFFF8C00),
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: Color(0xFFFF8C00),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 13),

                      const _FeatureRow(emoji: '💎', label: 'Exclusive Access'),
                      const SizedBox(height: 10),
                      const _FeatureRow(emoji: '🔥', label: 'Priority Exposure'),
                      const SizedBox(height: 10),
                      const _FeatureRow(emoji: '👑', label: 'VIP Perks'),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // ── CTA button ──
            GestureDetector(
              onTap: widget.onMeUPlusTap,
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  gradient: const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Color(0xFFFF6CA3),
                      Color(0xFFCC66FF),
                      Color(0xFF9B5CFF),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFBB8FFF).withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 7),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  _isPremium ? 'Manage Plan' : 'Upgrade Now',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Feature row ───────────────────────────────────────────────────────────────

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.emoji, required this.label});
  final String emoji;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 14)),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF3A3A52),
              fontWeight: FontWeight.w500,
              fontSize: 12.5,
              letterSpacing: -0.1,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Diamond illustration ──────────────────────────────────────────────────────

class _DiamondIllustration extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 90,
          height: 90,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF9DC4).withValues(alpha: 0.20),
                blurRadius: 26,
                spreadRadius: 6,
              ),
              BoxShadow(
                color: const Color(0xFFBBA8FF).withValues(alpha: 0.16),
                blurRadius: 18,
                spreadRadius: 3,
              ),
            ],
          ),
        ),
        SizedBox(
          width: 68,
          height: 68,
          child: CustomPaint(painter: _DiamondPainter()),
        ),
        Positioned(
          top: 6,
          right: 6,
          child: CustomPaint(
            size: const Size(10, 10),
            painter: _SparklePainter(color: const Color(0xFFBBA8FF)),
          ),
        ),
        Positioned(
          bottom: 10,
          left: 10,
          child: CustomPaint(
            size: const Size(8, 8),
            painter: _SparklePainter(color: const Color(0xFFFFADD4)),
          ),
        ),
      ],
    );
  }
}

class _DiamondPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Rect.fromLTWH(0, 0, w, h);
    final beltY = h * 0.38;
    final cx = w / 2;

    final tablePath = Path()
      ..moveTo(cx * 0.62, beltY * 0.22)
      ..lineTo(cx * 1.38, beltY * 0.22)
      ..lineTo(w * 0.82, beltY)
      ..lineTo(w * 0.18, beltY)
      ..close();
    canvas.drawPath(
      tablePath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xFFFFE4F2), const Color(0xFFFFBDD8)],
        ).createShader(rect),
    );

    final leftCrownPath = Path()
      ..moveTo(0, beltY * 0.55)
      ..lineTo(cx * 0.62, beltY * 0.22)
      ..lineTo(w * 0.18, beltY)
      ..close();
    canvas.drawPath(
      leftCrownPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [const Color(0xFFFF9DC4), const Color(0xFFEE80B8)],
        ).createShader(rect),
    );

    final rightCrownPath = Path()
      ..moveTo(w, beltY * 0.55)
      ..lineTo(cx * 1.38, beltY * 0.22)
      ..lineTo(w * 0.82, beltY)
      ..close();
    canvas.drawPath(
      rightCrownPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Color(0xFFFFCCE8), const Color(0xFFFFADD4)],
        ).createShader(rect),
    );

    final leftPavPath = Path()
      ..moveTo(w * 0.18, beltY)
      ..lineTo(cx, h)
      ..lineTo(cx, beltY)
      ..close();
    canvas.drawPath(
      leftPavPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Color(0xFFCC9FFF), const Color(0xFF9F6FFF)],
        ).createShader(rect),
    );

    final rightPavPath = Path()
      ..moveTo(w * 0.82, beltY)
      ..lineTo(cx, h)
      ..lineTo(cx, beltY)
      ..close();
    canvas.drawPath(
      rightPavPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [const Color(0xFFE0C4FF), const Color(0xFFBB95FF)],
        ).createShader(rect),
    );

    final midPavPath = Path()
      ..moveTo(cx - 1.5, beltY)
      ..lineTo(cx + 1.5, beltY)
      ..lineTo(cx, h)
      ..close();
    canvas.drawPath(
      midPavPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..style = PaintingStyle.fill,
    );

    final sheenPath = Path()
      ..moveTo(cx * 0.75, beltY * 0.26)
      ..lineTo(cx * 0.95, beltY * 0.26)
      ..lineTo(cx * 0.82, beltY * 0.46)
      ..lineTo(cx * 0.66, beltY * 0.46)
      ..close();
    canvas.drawPath(
      sheenPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.50)
        ..style = PaintingStyle.fill,
    );

    canvas.drawLine(
      Offset(w * 0.18, beltY),
      Offset(w * 0.82, beltY),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.28)
        ..strokeWidth = 0.7
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_DiamondPainter old) => false;
}

class _SparklePainter extends CustomPainter {
  const _SparklePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.width * 0.16
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width / 2;
    canvas.drawLine(Offset(cx, cy - r), Offset(cx, cy + r), paint);
    canvas.drawLine(Offset(cx - r, cy), Offset(cx + r, cy), paint);
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.color != color;
}