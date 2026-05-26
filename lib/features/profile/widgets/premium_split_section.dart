import 'package:flutter/material.dart';

import '../../premium/services/premium_service.dart';
import 'profile_dark_glass.dart';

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
    final isDark = ProfileDarkGlass.isActive(context);

    return Container(
      decoration: isDark
          ? ProfileDarkGlass.shell(
              borderRadius: BorderRadius.circular(28),
              purpleGlow: 0.16,
            )
          : BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFBBA8FF).withValues(alpha: 0.13),
                  blurRadius: 36,
                  spreadRadius: 0,
                  offset: const Offset(0, 14),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
      child: Stack(
        children: [
          if (isDark)
            Positioned(
              top: -60,
              right: -40,
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ProfileDarkGlass.accentViolet.withValues(alpha: 0.07),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 26),
            child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Hero Section ──────────────────────────────────────────────────
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left: badge + headline + subtitle
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Premium badge pill
                      _PremiumBadgePill(isPremium: _isPremium),

                      const SizedBox(height: 16),

                      // Headline
                      Text(
                        _isPremium
                            ? 'Your premium\nsuite is active.'
                            : 'Elevate your\nexperience.',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 25,
                          letterSpacing: -0.9,
                          height: 1.10,
                          color: isDark
                              ? ProfileDarkGlass.primaryText()
                              : const Color(0xFF12112A),
                        ),
                      ),

                      const SizedBox(height: 10),

                      Text(
                        _isPremium
                            ? 'Your elevated tools are\nactive and ready to use.'
                            : 'Unlock every premium feature\nand make every moment count.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: isDark
                              ? ProfileDarkGlass.secondaryText()
                              : const Color(0xFFB0B0BA),
                          height: 1.55,
                          fontSize: 13,
                          letterSpacing: -0.1,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 6),

                // Right: Diamond illustration
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: _DiamondIllustration(),
                ),
              ],
            ),

            const SizedBox(height: 26),

            // ── Thin separator ────────────────────────────────────────────────
            Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [
                          Colors.white.withValues(alpha: 0.0),
                          Colors.white.withValues(alpha: 0.10),
                          Colors.white.withValues(alpha: 0.0),
                        ]
                      : [
                          const Color(0xFFF0EEF8).withValues(alpha: 0.0),
                          const Color(0xFFF0EEF8),
                          const Color(0xFFF0EEF8).withValues(alpha: 0.0),
                        ],
                ),
              ),
            ),

            const SizedBox(height: 22),

            Text(
              'WHAT\'S INCLUDED',
              style: TextStyle(
                color: isDark
                    ? ProfileDarkGlass.secondaryText(0.45)
                    : const Color(0xFFCBC8D8),
                fontWeight: FontWeight.w700,
                fontSize: 10.5,
                letterSpacing: 1.4,
              ),
            ),

            const SizedBox(height: 14),

            // ── Stacked Premium Feature Cards ─────────────────────────────────
            _PremiumFeatureCard(
              icon: Icons.favorite_rounded,
              iconColor: const Color(0xFFFF6CA3),
              iconBgColor: const Color(0xFFFF6CA3),
              title: 'Soulmate Guesses',
              subtitle: 'Reveal your hidden connections',
              trailingLabel: _isPremium ? '$_guessesLeft left' : '10',
              trailingColor: const Color(0xFFFF6CA3),
            ),

            const SizedBox(height: 9),

            _PremiumFeatureCard(
              icon: Icons.bolt_rounded,
              iconColor: const Color(0xFFAA7FFF),
              iconBgColor: const Color(0xFFAA7FFF),
              title: 'Sparks',
              subtitle: 'Ignite instant connections',
              trailingLabel: _isPremium ? '$_sparksLeft left' : '10',
              trailingColor: const Color(0xFFAA7FFF),
            ),

            const SizedBox(height: 9),

            _PremiumFeatureCard(
              icon: Icons.rocket_launch_rounded,
              iconColor: const Color(0xFF9B5CFF),
              iconBgColor: const Color(0xFF9B5CFF),
              title: 'Profile Boosts',
              subtitle: 'Get seen by more people instantly',
              trailingLabel: _isPremium ? '$_boostsLeft left' : '3',
              trailingColor: const Color(0xFF9B5CFF),
            ),

            const SizedBox(height: 9),

            const _PremiumFeatureCard(
              icon: Icons.local_fire_department_rounded,
              iconColor: Color(0xFFFF8CB0),
              iconBgColor: Color(0xFFFF8CB0),
              title: 'Priority Exposure',
              subtitle: 'Rise to the top of every feed',
            ),

            const SizedBox(height: 9),

            const _PremiumFeatureCard(
              icon: Icons.workspace_premium_rounded,
              iconColor: Color(0xFFCC66FF),
              iconBgColor: Color(0xFFCC66FF),
              title: 'VIP Badge',
              subtitle: 'Stand out with exclusive status',
            ),

            const SizedBox(height: 9),

            const _PremiumFeatureCard(
              icon: Icons.diamond_rounded,
              iconColor: Color(0xFF8B8BFF),
              iconBgColor: Color(0xFF8B8BFF),
              title: 'Exclusive Access',
              subtitle: 'Unlock members-only features',
            ),

            const SizedBox(height: 26),

            // ── CTA Button ────────────────────────────────────────────────────
            GestureDetector(
              onTap: widget.onMeUPlusTap,
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: 58,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(29),
                  gradient: const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Color(0xFFFF6CA3),
                      Color(0xFFCC66FF),
                      Color(0xFF9B5CFF),
                    ],
                    stops: [0.0, 0.52, 1.0],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFBB8FFF).withValues(alpha: 0.42),
                      blurRadius: 24,
                      offset: const Offset(0, 9),
                    ),
                    BoxShadow(
                      color: const Color(0xFFFF6CA3).withValues(alpha: 0.20),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (!_isPremium) ...[
                      const Icon(
                        Icons.workspace_premium_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      _isPremium ? 'Manage Membership' : 'Upgrade to meU+',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (!_isPremium) ...[
              const SizedBox(height: 13),
              Center(
                child: Text(
                  'Cancel anytime · No commitment',
                  style: TextStyle(
                    color: isDark
                        ? ProfileDarkGlass.secondaryText(0.5)
                        : const Color(0xFFCBC8D8),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
            ],
            ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Premium Badge Pill ─────────────────────────────────────────────────────────

class _PremiumBadgePill extends StatelessWidget {
  const _PremiumBadgePill({required this.isPremium});

  final bool isPremium;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFFFF6CA3), Color(0xFFCC66FF)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFCC66FF).withValues(alpha: 0.28),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.workspace_premium_rounded,
            color: Colors.white,
            size: 13,
          ),
          const SizedBox(width: 5),
          Text(
            isPremium ? 'Premium Active' : 'meU+ Premium',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 12,
              letterSpacing: 0.15,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Premium Feature Card ──────────────────────────────────────────────────────

class _PremiumFeatureCard extends StatelessWidget {
  const _PremiumFeatureCard({
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
    required this.title,
    required this.subtitle,
    this.trailingLabel,
    this.trailingColor,
  });

  final IconData icon;
  final Color iconColor;

  /// The base color used to derive a soft background (10% opacity applied here).
  final Color iconBgColor;

  final String title;
  final String subtitle;

  /// When provided, shows a pill count badge instead of the check circle.
  final String? trailingLabel;
  final Color? trailingColor;

  @override
  Widget build(BuildContext context) {
    final isDark = ProfileDarkGlass.isActive(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : const Color(0xFFFAF9FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? ProfileDarkGlass.glassBorder(0.08)
              : const Color(0xFFF0EDF8),
          width: 1.0,
        ),
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: Colors.purple.withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.028),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: iconBgColor.withValues(alpha: isDark ? 0.18 : 0.10),
              shape: BoxShape.circle,
              boxShadow: isDark
                  ? [
                      BoxShadow(
                        color: iconColor.withValues(alpha: 0.2),
                        blurRadius: 12,
                        spreadRadius: -2,
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              icon,
              color: iconColor,
              size: 21,
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: isDark
                        ? ProfileDarkGlass.primaryText()
                        : const Color(0xFF12112A),
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    letterSpacing: -0.25,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: isDark
                        ? ProfileDarkGlass.secondaryText()
                        : const Color(0xFFB0B0BA),
                    fontWeight: FontWeight.w400,
                    fontSize: 11.5,
                    letterSpacing: -0.1,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          // ── Trailing: count badge OR check circle ─────────────────────────
          if (trailingLabel != null && trailingColor != null)
            _CountBadge(
              label: trailingLabel!,
              color: trailingColor!,
            )
          else
            _CheckCircle(),
        ],
      ),
    );
  }
}

// ── Count Badge ───────────────────────────────────────────────────────────────

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = ProfileDarkGlass.isActive(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: color.withValues(alpha: isDark ? 0.16 : 0.10),
        border: isDark
            ? Border.all(color: color.withValues(alpha: 0.22), width: 0.8)
            : null,
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
          letterSpacing: -0.2,
        ),
      ),
    );
  }
}

// ── Check Circle ─────────────────────────────────────────────────────────────

class _CheckCircle extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFCC66FF), Color(0xFF9B5CFF)],
        ),
      ),
      child: const Icon(
        Icons.check_rounded,
        color: Colors.white,
        size: 16,
      ),
    );
  }
}

// ── Diamond Illustration ──────────────────────────────────────────────────────

class _DiamondIllustration extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isDark = ProfileDarkGlass.isActive(context);
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF9DC4)
                    .withValues(alpha: isDark ? 0.14 : 0.22),
                blurRadius: 28,
                spreadRadius: isDark ? 4 : 8,
              ),
              BoxShadow(
                color: const Color(0xFFBBA8FF)
                    .withValues(alpha: isDark ? 0.12 : 0.18),
                blurRadius: 20,
                spreadRadius: isDark ? 2 : 4,
              ),
            ],
          ),
        ),
        // Diamond
        SizedBox(
          width: 70,
          height: 70,
          child: CustomPaint(painter: _DiamondPainter()),
        ),
        // Sparkles
        Positioned(
          top: 5,
          right: 6,
          child: CustomPaint(
            size: const Size(11, 11),
            painter: _SparklePainter(color: const Color(0xFFBBA8FF)),
          ),
        ),
        Positioned(
          bottom: 10,
          left: 8,
          child: CustomPaint(
            size: const Size(8, 8),
            painter: _SparklePainter(color: const Color(0xFFFFADD4)),
          ),
        ),
        Positioned(
          top: 18,
          left: 4,
          child: CustomPaint(
            size: const Size(6, 6),
            painter: _SparklePainter(color: const Color(0xFFCC66FF).withValues(alpha: 0.60)),
          ),
        ),
      ],
    );
  }
}

// ── Diamond Painter ───────────────────────────────────────────────────────────

class _DiamondPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Rect.fromLTWH(0, 0, w, h);
    final beltY = h * 0.38;
    final cx = w / 2;

    // Table facet (top flat face)
    final tablePath = Path()
      ..moveTo(cx * 0.62, beltY * 0.22)
      ..lineTo(cx * 1.38, beltY * 0.22)
      ..lineTo(w * 0.82, beltY)
      ..lineTo(w * 0.18, beltY)
      ..close();
    canvas.drawPath(
      tablePath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFE4F2), Color(0xFFFFBDD8)],
        ).createShader(rect),
    );

    // Left crown facet
    final leftCrownPath = Path()
      ..moveTo(0, beltY * 0.55)
      ..lineTo(cx * 0.62, beltY * 0.22)
      ..lineTo(w * 0.18, beltY)
      ..close();
    canvas.drawPath(
      leftCrownPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFFF9DC4), Color(0xFFEE80B8)],
        ).createShader(rect),
    );

    // Right crown facet
    final rightCrownPath = Path()
      ..moveTo(w, beltY * 0.55)
      ..lineTo(cx * 1.38, beltY * 0.22)
      ..lineTo(w * 0.82, beltY)
      ..close();
    canvas.drawPath(
      rightCrownPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFCCE8), Color(0xFFFFADD4)],
        ).createShader(rect),
    );

    // Left pavilion
    final leftPavPath = Path()
      ..moveTo(w * 0.18, beltY)
      ..lineTo(cx, h)
      ..lineTo(cx, beltY)
      ..close();
    canvas.drawPath(
      leftPavPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFCC9FFF), Color(0xFF9F6FFF)],
        ).createShader(rect),
    );

    // Right pavilion
    final rightPavPath = Path()
      ..moveTo(w * 0.82, beltY)
      ..lineTo(cx, h)
      ..lineTo(cx, beltY)
      ..close();
    canvas.drawPath(
      rightPavPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFE0C4FF), Color(0xFFBB95FF)],
        ).createShader(rect),
    );

    // Mid pavilion seam highlight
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

    // Table sheen / internal highlight
    final sheenPath = Path()
      ..moveTo(cx * 0.75, beltY * 0.26)
      ..lineTo(cx * 0.95, beltY * 0.26)
      ..lineTo(cx * 0.82, beltY * 0.46)
      ..lineTo(cx * 0.66, beltY * 0.46)
      ..close();
    canvas.drawPath(
      sheenPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.52)
        ..style = PaintingStyle.fill,
    );

    // Girdle line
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

// ── Sparkle Painter ───────────────────────────────────────────────────────────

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