import 'package:flutter/material.dart';

import '../../premium/services/paywall_service.dart';
import '../../premium/services/premium_service.dart';

class BoostProfileCard extends StatefulWidget {
  const BoostProfileCard({super.key});

  @override
  State<BoostProfileCard> createState() => _BoostProfileCardState();
}

class _BoostProfileCardState extends State<BoostProfileCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isPremium = PremiumService.instance.isPremium;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        if (!isPremium) {
          PaywallService.instance.showForBoost(context);
          return;
        }

        // TODO:
        // Real boost activation logic will be implemented later
      },
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: SizedBox(
          height: 116,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFFFF0F6),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFAABB).withValues(alpha: 0.13),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                _GlowIconOrb(
                  size: 56,
                  gradient: const [
                    Color(0xFFFF7EB3),
                    Color(0xFFFF5C66),
                  ],
                  glowColor: const Color(0xFFFFAABB),
                  icon: Icons.rocket_launch_rounded,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Boost Profile',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          letterSpacing: -0.3,
                          color: Color(0xFF1A1A2E),
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isPremium ? 'Activate Boost' : 'Premium Only',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          letterSpacing: -0.1,
                          color: isPremium
                              ? const Color(0xFFFF6CA3)
                              : const Color(0xFFB26DFF),
                          height: 1.0,
                        ),
                      ),
                      if (!isPremium) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(100),
                            color: const Color(0xFFB26DFF).withValues(alpha: 0.12),
                            border: Border.all(
                              color: const Color(0xFFB26DFF).withValues(alpha: 0.28),
                            ),
                          ),
                          child: const Text(
                            'meU+ Exclusive',
                            style: TextStyle(
                              color: Color(0xFFB26DFF),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GlowIconOrb extends StatelessWidget {
  const _GlowIconOrb({
    required this.size,
    required this.gradient,
    required this.glowColor,
    required this.icon,
  });

  final double size;
  final List<Color> gradient;
  final Color glowColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradient,
        ),
        boxShadow: [
          BoxShadow(
            color: glowColor.withValues(alpha: 0.44),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.55),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          icon,
          color: Colors.white,
          size: size * 0.44,
        ),
      ),
    );
  }
}