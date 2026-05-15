import 'dart:async';

import 'package:flutter/material.dart';

import '../../boost/models/boost_completed_session.dart';
import '../../boost/services/boost_service.dart';
import '../../premium/services/paywall_service.dart';
import '../../premium/services/premium_service.dart';

class BoostProfileCard extends StatefulWidget {
  const BoostProfileCard({super.key});

  @override
  State<BoostProfileCard> createState() => _BoostProfileCardState();
}

class _BoostProfileCardState extends State<BoostProfileCard>
    with SingleTickerProviderStateMixin {
  bool _pressed = false;
  bool _isActivating = false;
  Timer? _boostCountdownTicker;
  Timer? _boostStatsPoll;
  late final AnimationController _pulseController;
  late final CurvedAnimation _pulseCurve;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _pulseCurve = CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOutCubic,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await BoostService.instance.syncBoostState();
      await BoostService.instance.refreshBoostQuota();
      if (!mounted) return;
      setState(() {});
      if (BoostService.instance.isBoostActive) {
        await BoostService.instance.refreshLiveSessionStats();
        if (!mounted) return;
        _startBoostCountdownTicker();
        _startPulseIfActive();
        _startBoostStatsPoll();
      }
    });
  }

  @override
  void dispose() {
    _stopBoostCountdownTicker();
    _stopBoostStatsPoll();
    _pulseCurve.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _startBoostCountdownTicker() {
    _boostCountdownTicker?.cancel();
    _boostCountdownTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final boost = BoostService.instance;
      final active = boost.isBoostActive;
      final remaining = boost.remainingBoostTime;
      if (!active || remaining <= Duration.zero) {
        _stopBoostCountdownTicker();
        _stopBoostStatsPoll();
        _stopPulse();
        BoostService.instance.syncBoostState().then((_) async {
          await BoostService.instance.refreshBoostQuota();
          if (mounted) setState(() {});
        });
        return;
      }
      setState(() {});
    });
  }

  void _stopBoostCountdownTicker() {
    _boostCountdownTicker?.cancel();
    _boostCountdownTicker = null;
  }

  void _startPulseIfActive() {
    if (!BoostService.instance.isBoostActive) return;
    if (!_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    }
  }

  void _stopPulse() {
    if (_pulseController.isAnimating) {
      _pulseController.stop();
    }
    _pulseController.value = 0;
  }

  void _startBoostStatsPoll() {
    _boostStatsPoll?.cancel();
    if (!BoostService.instance.isBoostActive) return;
    _boostStatsPoll = Timer.periodic(const Duration(seconds: 6), (_) async {
      if (!mounted) return;
      if (!BoostService.instance.isBoostActive) {
        _stopBoostStatsPoll();
        return;
      }
      await BoostService.instance.refreshLiveSessionStats();
      if (mounted) setState(() {});
    });
  }

  void _stopBoostStatsPoll() {
    _boostStatsPoll?.cancel();
    _boostStatsPoll = null;
  }

  String _formatBoostRemainingMmSs(Duration remaining) {
    final safe = remaining.isNegative ? Duration.zero : remaining;
    final totalSeconds = safe.inSeconds.clamp(0, 86400);
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    return '$mm:$ss remaining';
  }

  String _boostsRemainingLabel(int n) {
    if (n <= 0) return 'Monthly Boost Limit Reached';
    if (n == 1) return '1 Boost Left';
    return '$n Boosts Left';
  }

  @override
  Widget build(BuildContext context) {
    final isPremium = PremiumService.instance.isPremium;
    final boostService = BoostService.instance;
    final isBoostActive = boostService.isBoostActive;
    final remaining = boostService.remainingBoostTime;
    final bool premiumInteractiveTap =
        isPremium && !_isActivating && !isBoostActive;

    return AbsorbPointer(
      absorbing: _isActivating,
      child: GestureDetector(
        onTapDown: (_) {
          if (!isPremium || premiumInteractiveTap) {
            setState(() => _pressed = true);
          }
        },
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () async {
          if (!isPremium) {
            PaywallService.instance.showForBoost(context);
            return;
          }
          if (_isActivating || isBoostActive) return;

          setState(() => _isActivating = true);

          final result = await BoostService.instance.activateBoost();

          if (!context.mounted) return;

          setState(() => _isActivating = false);

          switch (result) {
            case BoostActivationResult.success:
              _startBoostCountdownTicker();
              _startPulseIfActive();
              _startBoostStatsPoll();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: const Color(0xFFF5E6FF),
                  elevation: 6,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  content: const Text(
                    'Boost activated for 30 minutes 🚀',
                    style: TextStyle(
                      color: Color(0xFF4A3A5C),
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              );
            case BoostActivationResult.noQuotaRemaining:
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: const Color(0xFFF5E6FF),
                  elevation: 6,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  content: const Text(
                    'No boosts remaining this month',
                    style: TextStyle(
                      color: Color(0xFF4A3A5C),
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              );
            case BoostActivationResult.notPremium:
            case BoostActivationResult.alreadyActive:
            case BoostActivationResult.failed:
              if (result != BoostActivationResult.alreadyActive) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: const Color(0xFFFFE8F0),
                    elevation: 6,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    content: const Text(
                      'Unable to activate boost',
                      style: TextStyle(
                        color: Color(0xFF4A3A5C),
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                );
              }
          }
        },
        child: AnimatedScale(
          scale: _pressed ? 0.94 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            height: isBoostActive ? 188 : 122,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0F6),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFFAABB).withValues(
                      alpha: isBoostActive ? 0.28 : 0.13,
                    ),
                    blurRadius: isBoostActive ? 22 : 12,
                    spreadRadius: isBoostActive ? 1 : 0,
                    offset: Offset(0, isBoostActive ? 5 : 3),
                  ),
                  if (isBoostActive)
                    BoxShadow(
                      color: const Color(0xFFFF7EB3).withValues(alpha: 0.18),
                      blurRadius: 28,
                      spreadRadius: 0,
                      offset: const Offset(0, 2),
                    ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Row(
                    children: [
                      if (isBoostActive)
                        AnimatedBuilder(
                          animation: _pulseCurve,
                          builder: (context, _) {
                            return _GlowIconOrb(
                              size: 56,
                              gradient: const [
                                Color(0xFFFF9BC6),
                                Color(0xFFFF6B7A),
                              ],
                              glowColor: const Color(0xFFFFAABB),
                              icon: Icons.rocket_launch_rounded,
                              activeBoost: true,
                              pulseT: _pulseCurve.value,
                            );
                          },
                        )
                      else
                        _GlowIconOrb(
                          size: 56,
                          gradient: const [
                            Color(0xFFFF7EB3),
                            Color(0xFFFF5C66),
                          ],
                          glowColor: const Color(0xFFFFAABB),
                          icon: Icons.rocket_launch_rounded,
                          activeBoost: false,
                          pulseT: null,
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
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              switchInCurve: Curves.easeOut,
                              switchOutCurve: Curves.easeIn,
                              transitionBuilder: (child, anim) {
                                return FadeTransition(
                                  opacity: anim,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0, 0.06),
                                      end: Offset.zero,
                                    ).animate(anim),
                                    child: child,
                                  ),
                                );
                              },
                              child: KeyedSubtree(
                                key: ValueKey<String>(
                                  !isPremium
                                      ? 'premium_gate'
                                      : _isActivating
                                          ? 'activating'
                                          : isBoostActive
                                              ? 'active'
                                              : 'idle',
                                ),
                                child: _buildSubtitleColumn(
                                  isPremium: isPremium,
                                  isBoostActive: isBoostActive,
                                  remaining: remaining,
                                ),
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
                                  color: const Color(0xFFB26DFF)
                                      .withValues(alpha: 0.12),
                                  border: Border.all(
                                    color: const Color(0xFFB26DFF)
                                        .withValues(alpha: 0.28),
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
                  if (isBoostActive && !_isActivating)
                    const Positioned(
                      top: -4,
                      right: 0,
                      child: _LiveBoostBadge(),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSubtitleColumn({
    required bool isPremium,
    required bool isBoostActive,
    required Duration remaining,
  }) {
    if (!isPremium) {
      return Text(
        'Premium Only',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 12,
          letterSpacing: -0.1,
          color: const Color(0xFFB26DFF),
          height: 1.0,
        ),
      );
    }
    if (_isActivating) {
      return Row(
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: const Color(0xFFFF6CA3),
            ),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Activating…',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                letterSpacing: -0.1,
                color: Color(0xFFFF6CA3),
                height: 1.0,
              ),
            ),
          ),
        ],
      );
    }
    if (isBoostActive) {
      return ValueListenableBuilder<BoostLiveSessionStats>(
        valueListenable: BoostService.instance.liveSessionStats,
        builder: (context, stats, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '🚀 Boost Active',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                  letterSpacing: -0.15,
                  color: Color(0xFFFF6CA3),
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                _formatBoostRemainingMmSs(remaining),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                  letterSpacing: -0.05,
                  color: const Color(0xFFFF6CA3).withValues(alpha: 0.88),
                  height: 1.0,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 8),
              _BoostMetricLine(
                value: stats.impressions,
                singular: 'profile view',
                plural: 'profile views',
              ),
              const SizedBox(height: 3),
              _BoostMetricLine(
                value: stats.likes,
                singular: 'new like',
                plural: 'new likes',
              ),
              const SizedBox(height: 3),
              _BoostMetricLine(
                value: stats.matches,
                singular: 'new match',
                plural: 'new matches',
              ),
            ],
          );
        },
      );
    }
    return ValueListenableBuilder<int>(
      valueListenable: BoostService.instance.boostsRemaining,
      builder: (context, quota, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Activate Boost',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                letterSpacing: -0.1,
                color: Color(0xFFFF6CA3),
                height: 1.0,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              _boostsRemainingLabel(quota),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 10,
                letterSpacing: 0.05,
                color: const Color(0xFFB26DFF).withValues(alpha: 0.72),
                height: 1.05,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BoostMetricLine extends StatefulWidget {
  const _BoostMetricLine({
    required this.value,
    required this.singular,
    required this.plural,
  });

  final int value;
  final String singular;
  final String plural;

  @override
  State<_BoostMetricLine> createState() => _BoostMetricLineState();
}

class _BoostMetricLineState extends State<_BoostMetricLine> {
  late int _from;

  @override
  void initState() {
    super.initState();
    _from = widget.value;
  }

  @override
  void didUpdateWidget(covariant _BoostMetricLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _from = oldWidget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: _from, end: widget.value),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      onEnd: () {
        if (mounted) setState(() => _from = widget.value);
      },
      builder: (context, v, _) {
        final label = v == 1 ? widget.singular : widget.plural;
        return Text(
          '+$v $label',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 10.5,
            letterSpacing: -0.05,
            height: 1.05,
            color: const Color(0xFF4A3A5C).withValues(alpha: 0.78),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        );
      },
    );
  }
}

class _LiveBoostBadge extends StatelessWidget {
  const _LiveBoostBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(100),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFF8AD8),
            Color(0xFFE8B4FF),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF8AD8).withValues(alpha: 0.45),
            blurRadius: 10,
            spreadRadius: 0,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: const Text(
        'LIVE',
        style: TextStyle(
          color: Color(0xFF2D1B3D),
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
          height: 1.0,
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
    this.activeBoost = false,
    this.pulseT,
  });

  final double size;
  final List<Color> gradient;
  final Color glowColor;
  final IconData icon;
  final bool activeBoost;
  /// 0–1 eased phase when boosting; null when idle (no pulse).
  final double? pulseT;

  @override
  Widget build(BuildContext context) {
    final t = pulseT;
    final pulse = t != null ? (0.5 + 0.5 * t) : 1.0;

    final glowAlpha = activeBoost
        ? (0.56 + 0.08 * pulse).clamp(0.52, 0.68)
        : 0.44;
    final blurOuter = activeBoost ? (24.0 + 4.0 * pulse) : 18.0;
    final blurInner = activeBoost ? (12.0 + 3.0 * pulse) : 10.0;
    final offsetY = activeBoost ? (9.0 + 1.5 * pulse) : 8.0;
    final extraPinkBlur = activeBoost ? (14.0 + 4.0 * pulse) : 0.0;
    final extraPinkAlpha = activeBoost ? (0.30 + 0.10 * pulse) : 0.0;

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
            color: glowColor.withValues(alpha: glowAlpha),
            blurRadius: blurOuter,
            offset: Offset(0, offsetY),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: activeBoost ? 0.72 : 0.55),
            blurRadius: blurInner,
            offset: const Offset(0, -2),
          ),
          if (activeBoost)
            BoxShadow(
              color: const Color(0xFFFF7EB3).withValues(alpha: extraPinkAlpha),
              blurRadius: extraPinkBlur,
              spreadRadius: 0.5 + 0.5 * pulse,
              offset: Offset(0, 3 + pulse),
            ),
        ],
      ),
      child: Center(
        child: Icon(
          icon,
          color: Colors.white,
          size: size * (activeBoost ? 0.48 : 0.44),
        ),
      ),
    );
  }
}
