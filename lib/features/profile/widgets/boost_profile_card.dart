import 'dart:async';

import 'package:flutter/material.dart';

import '../../boost/models/boost_completed_session.dart';
import '../../boost/services/boost_service.dart';
import '../../premium/services/paywall_service.dart';
import '../../premium/services/premium_service.dart';
import 'profile_dark_glass.dart';

// ═══════════════════════════════════════════════════════════════════════════════
// Design Tokens — richness pass
// Every value is intentionally ~15-25% more saturated/present than the prior
// palette, while staying firmly in "quiet luxury" territory.
// ═══════════════════════════════════════════════════════════════════════════════

class _P {
  // ── Card surface ────────────────────────────────────────────────────────────
  // Subtle warm-lavender gradient instead of a flat near-white.
  static const cardTop    = Color(0xFFFEFAFF); // cool pearl
  static const cardBottom = Color(0xFFF8F2FD); // very faint violet blush

  // ── Violet system (active state) ─────────────────────────────────────────
  // Richer and more confident than the previous dust-orchid.
  static const violetDeep   = Color(0xFF6B54A8); // deep orchid — hero moments
  static const violetCore   = Color(0xFF7B66B8); // primary label / badge
  static const violetMid    = Color(0xFF9A82D0); // secondary / icons
  static const violetSoft   = Color(0xFFBBAEE0); // borders — visible but calm
  static const violetGhost  = Color(0xFFE8DAFA); // pill / badge surface
  static const violetShadow = Color(0xFF8068B8); // shadow tint

  // ── Rose system (idle state) ───────────────────────────────────────────────
  static const roseDeep   = Color(0xFFBF5F8A); // idle CTA — clear, not loud
  static const roseSoft   = Color(0xFFD98FB0); // secondary idle
  static const roseGhost  = Color(0xFFF5E4EE); // idle surface
  static const roseShadow = Color(0xFFBF7EA0); // idle shadow tint

  // ── Typography ─────────────────────────────────────────────────────────────
  static const ink        = Color(0xFF17102A); // near-black, violet cast
  static const inkMid     = Color(0xFF3E3058); // body / section label
  static const inkSubtle  = Color(0xFF6E5E88); // subdued info
  static const inkFaint   = Color(0xFF9E8FBA); // placeholder / ghost label

  // ── Atmospheric orb fills (card background layers) ────────────────────────
  static const atmBlush   = Color(0xFFFDE8F4); // blush circle — bottom-left
  static const atmViolet  = Color(0xFFECE0FF); // violet circle — top-right

  // ── Shadows ────────────────────────────────────────────────────────────────
  static const shadowBase = Color(0xFFAA96CC);
}

// ═══════════════════════════════════════════════════════════════════════════════
// BoostProfileCard
// ═══════════════════════════════════════════════════════════════════════════════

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

  // ── Lifecycle ──────────────────────────────────────────────────────────────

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

  // ── Timers / poll — untouched ──────────────────────────────────────────────

  void _startBoostCountdownTicker() {
    _boostCountdownTicker?.cancel();
    _boostCountdownTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final boost     = BoostService.instance;
      final active    = boost.isBoostActive;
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
    if (_pulseController.isAnimating) _pulseController.stop();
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

  // ── Formatters ─────────────────────────────────────────────────────────────

  String _formatRemaining(Duration remaining) {
    final safe  = remaining.isNegative ? Duration.zero : remaining;
    final total = safe.inSeconds.clamp(0, 86400);
    final m     = total ~/ 60;
    final s     = total % 60;
    return '${m}m ${s.toString().padLeft(2, '0')}s left';
  }

  // Short version for the compact active tile: "25m left" or "0m 42s left"
  String _formatRemainingShort(Duration remaining) {
    final safe  = remaining.isNegative ? Duration.zero : remaining;
    final total = safe.inSeconds.clamp(0, 86400);
    final m     = total ~/ 60;
    final s     = total % 60;
    return m > 0 ? '${m}m left' : '${s}s left';
  }

  String _boostsRemainingLabel(int n) {
    if (n <= 0) return 'Monthly limit reached';
    if (n == 1) return '1 boost remaining';
    return '$n boosts remaining';
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = ProfileDarkGlass.isActive(context);
    final isPremium = PremiumService.instance.isPremium;
    final svc       = BoostService.instance;
    final isActive  = svc.isBoostActive;
    final remaining = svc.remainingBoostTime;
    final tapReady  = isPremium && !_isActivating && !isActive;

    return AbsorbPointer(
      absorbing: _isActivating,
      child: GestureDetector(
        onTapDown:   (_) { if (!isPremium || tapReady) setState(() => _pressed = true); },
        onTapUp:     (_) => setState(() => _pressed = false),
        onTapCancel: ()  => setState(() => _pressed = false),
        onTap: () async {
          if (!isPremium) {
            PaywallService.instance.showForBoost(context);
            return;
          }
          if (_isActivating || isActive) return;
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
                _snackBar('Boost activated · 30 minutes started'),
              );
            case BoostActivationResult.noQuotaRemaining:
              ScaffoldMessenger.of(context).showSnackBar(
                _snackBar('No boosts remaining this month'),
              );
            case BoostActivationResult.notPremium:
            case BoostActivationResult.alreadyActive:
            case BoostActivationResult.failed:
              if (result != BoostActivationResult.alreadyActive) {
                ScaffoldMessenger.of(context).showSnackBar(
                  _snackBar('Unable to activate boost', error: true),
                );
              }
          }
        },

        child: AnimatedScale(
          scale: _pressed ? 0.965 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutCubic,
            height: 122,
            child: _CardShell(
              isBoostActive: isActive,
              isDark: isDark,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Orb
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: isActive
                            ? AnimatedBuilder(
                                animation: _pulseCurve,
                                builder: (_, __) => _GlowOrb(
                                  activeBoost: true,
                                  pulseT: _pulseCurve.value,
                                  isDark: isDark,
                                ),
                              )
                            : _GlowOrb(
                                activeBoost: false,
                                pulseT: null,
                                isDark: isDark,
                              ),
                      ),

                      const SizedBox(width: 16),

                      // Content column
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Title — hidden when active (active body carries its own title)
                            if (!isActive)
                              Text(
                                'Boost',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                  letterSpacing: -0.7,
                                  color: isDark
                                      ? ProfileDarkGlass.primaryText()
                                      : _P.ink,
                                  height: 1.1,
                                ),
                              ),

                            if (!isActive) const SizedBox(height: 6),

                            // Animated body
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 260),
                              switchInCurve: Curves.easeOut,
                              switchOutCurve: Curves.easeIn,
                              transitionBuilder: (child, anim) =>
                                  FadeTransition(
                                    opacity: anim,
                                    child: SlideTransition(
                                      position: Tween<Offset>(
                                        begin: const Offset(0, 0.04),
                                        end: Offset.zero,
                                      ).animate(anim),
                                      child: child,
                                    ),
                                  ),
                              child: KeyedSubtree(
                                key: ValueKey(
                                  !isPremium      ? 'gate'
                                  : _isActivating ? 'activating'
                                  : isActive      ? 'active'
                                                  : 'idle',
                                ),
                                child: _buildBody(
                                  isDark: isDark,
                                  isPremium: isPremium,
                                  isBoostActive: isActive,
                                  remaining: remaining,
                                ),
                              ),
                            ),

                            if (!isPremium) ...[
                              const SizedBox(height: 10),
                              const _ExclusiveBadge(),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),

                  // BOOSTING badge
                  if (isActive && !_isActivating)
                    AnimatedBuilder(
                      animation: _pulseCurve,
                      builder: (_, __) => Positioned(
                        top: 2,
                        right: 0,
                        child: _BoostingBadge(pulseT: _pulseCurve.value),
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

  // ── Body builder ───────────────────────────────────────────────────────────

  Widget _buildBody({
    required bool isDark,
    required bool isPremium,
    required bool isBoostActive,
    required Duration remaining,
  }) {
    if (!isPremium) {
      return Text(
        'Premium only',
        maxLines: 1,
        style: TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 13,
          letterSpacing: -0.1,
          color: isDark ? ProfileDarkGlass.accentLavender : _P.violetMid,
          height: 1.15,
        ),
      );
    }

    if (_isActivating) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 13,
            height: 13,
            child: CircularProgressIndicator(
              strokeWidth: 1.8,
              valueColor: AlwaysStoppedAnimation(
                isDark ? ProfileDarkGlass.accentLavender : _P.violetMid,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Text(
            'Activating…',
            maxLines: 1,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              letterSpacing: -0.15,
              color: isDark ? ProfileDarkGlass.accentPink : _P.violetCore,
              height: 1.15,
            ),
          ),
        ],
      );
    }

    if (isBoostActive) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Boost Active',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: isDark
                  ? ProfileDarkGlass.primaryText()
                  : _P.violetDeep,
              letterSpacing: -0.3,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _formatRemainingShort(remaining),
            maxLines: 1,
            style: TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 12,
              color: isDark
                  ? ProfileDarkGlass.secondaryText()
                  : _P.violetMid,
              letterSpacing: -0.1,
              height: 1.1,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      );
    }

    return ValueListenableBuilder<int>(
      valueListenable: BoostService.instance.boostsRemaining,
      builder: (context, quota, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Tap to activate',
              maxLines: 1,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                letterSpacing: -0.2,
                color: isDark ? ProfileDarkGlass.accentPink : _P.roseDeep,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              _boostsRemainingLabel(quota),
              maxLines: 1,
              style: TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 11.5,
                letterSpacing: -0.05,
                color: isDark
                    ? ProfileDarkGlass.secondaryText(0.58)
                    : _P.inkFaint,
                height: 1.2,
              ),
            ),
          ],
        );
      },
    );
  }

  // ── SnackBar ───────────────────────────────────────────────────────────────

  SnackBar _snackBar(String text, {bool error = false}) {
    return SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? const Color(0xFFFFF0F5) : const Color(0xFFF2EAFF),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      content: Text(
        text,
        style: TextStyle(
          color: error ? const Color(0xFF943055) : _P.violetDeep,
          fontWeight: FontWeight.w600,
          fontSize: 13.5,
          letterSpacing: -0.1,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// _CardShell — gradient surface, richer depth layering
// ═══════════════════════════════════════════════════════════════════════════════

class _CardShell extends StatelessWidget {
  const _CardShell({
    required this.isBoostActive,
    required this.isDark,
    required this.child,
  });

  final bool isBoostActive;
  final bool isDark;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      clipBehavior: Clip.antiAlias,
      decoration: isDark
          ? ProfileDarkGlass.shell(
              borderRadius: BorderRadius.circular(22),
              purpleGlow: isBoostActive ? 0.18 : 0.12,
              gradientColors: const [
                ProfileDarkGlass.surfaceLift,
                ProfileDarkGlass.surfaceMid,
                ProfileDarkGlass.surfaceDeep,
              ],
            )
          : BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_P.cardTop, _P.cardBottom],
              ),
              boxShadow: [
                BoxShadow(
                  color: _P.shadowBase.withValues(alpha: 0.22),
                  blurRadius: 24,
                  spreadRadius: 0,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: _P.violetShadow.withValues(
                    alpha: isBoostActive ? 0.14 : 0.07,
                  ),
                  blurRadius: isBoostActive ? 36 : 20,
                  spreadRadius: 0,
                  offset: Offset(0, isBoostActive ? 12 : 6),
                ),
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.80),
                  blurRadius: 0,
                  spreadRadius: 0,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
      child: Stack(
        children: [
          if (isDark) ...[
            Positioned(
              top: -42,
              right: -32,
              child: Container(
                width: 148,
                height: 148,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ProfileDarkGlass.accentViolet.withValues(alpha: 0.10),
                ),
              ),
            ),
            Positioned(
              bottom: -38,
              left: -26,
              child: Container(
                width: 122,
                height: 122,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ProfileDarkGlass.accentPink.withValues(alpha: 0.08),
                ),
              ),
            ),
          ] else ...[
            Positioned(
              top: -42,
              right: -32,
              child: Container(
                width: 148,
                height: 148,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _P.atmViolet.withValues(alpha: 0.72),
                ),
              ),
            ),
            Positioned(
              bottom: -38,
              left: -26,
              child: Container(
                width: 122,
                height: 122,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _P.atmBlush.withValues(alpha: 0.80),
                ),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
            child: child,
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// _GlowOrb — richer jewel gradient, cinematic glow
// ═══════════════════════════════════════════════════════════════════════════════

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({
    required this.activeBoost,
    required this.pulseT,
    this.isDark = false,
  });

  static const double _szIdle   = 54;
  static const double _szActive = 46;
  final bool activeBoost;
  final double? pulseT;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final t         = pulseT ?? 0.0;
    final sz        = activeBoost ? _szActive : _szIdle;
    // Glow amplitude wider — makes the breathing feel more alive
    final glowAlpha = activeBoost
        ? (isDark ? 0.34 + 0.12 * t : 0.26 + 0.10 * t)
        : (isDark ? 0.22 : 0.16);
    final blurR     = activeBoost ? (22.0 + 6.0 * t) : (isDark ? 20.0 : 16.0);
    final offsetY   = activeBoost ? (9.0 + 2.0 * t)  : 7.0;

    // Active: rich violet-orchid; idle: warm dusty rose.
    // Both are more saturated than the previous iteration.
    final topColor    = activeBoost ? const Color(0xFFCB9FE8) : const Color(0xFFD4A0C0);
    final bottomColor = activeBoost ? const Color(0xFF9070C8) : const Color(0xFFB878A0);
    final shadowColor = activeBoost ? _P.violetShadow : _P.roseShadow;

    return Container(
      width: sz,
      height: sz,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topColor, bottomColor],
        ),
        boxShadow: [
          // Main ambient glow
          BoxShadow(
            color: shadowColor.withValues(alpha: glowAlpha),
            blurRadius: blurR,
            offset: Offset(0, offsetY),
          ),
          if (!isDark)
            BoxShadow(
              color: Colors.white.withValues(alpha: activeBoost ? 0.38 : 0.28),
              blurRadius: 8,
              offset: const Offset(-1.5, -2),
            ),
          // Subtle inner warmth at the bottom edge (depth)
          if (activeBoost)
            BoxShadow(
              color: const Color(0xFF7050B0).withValues(alpha: 0.20 + 0.08 * t),
              blurRadius: 10,
              spreadRadius: -4,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: Center(
        child: Icon(
          Icons.rocket_launch_rounded,
          color: Colors.white.withValues(alpha: 0.95),
          size: sz * 0.44,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// _TimerPill — richer surface, bolder text
// ═══════════════════════════════════════════════════════════════════════════════

class _TimerPill extends StatelessWidget {
  const _TimerPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(100),
        // Richer ghost — was #EDE6F7, now a fuller lavender tint
        color: _P.violetGhost,
        border: Border.all(
          color: _P.violetSoft.withValues(alpha: 0.35),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: _P.violetShadow.withValues(alpha: 0.10),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.schedule_rounded,
            size: 12,
            color: _P.violetCore.withValues(alpha: 0.80),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              letterSpacing: -0.1,
              color: _P.violetDeep,
              height: 1.0,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// _MetricCard — richer tinted surface, stronger borders, vivid icon
// ═══════════════════════════════════════════════════════════════════════════════

class _MetricCard extends StatefulWidget {
  const _MetricCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final int      value;
  final String   label;

  @override
  State<_MetricCard> createState() => _MetricCardState();
}

class _MetricCardState extends State<_MetricCard> {
  late int _from;

  @override
  void initState() {
    super.initState();
    _from = widget.value;
  }

  @override
  void didUpdateWidget(covariant _MetricCard old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _from = old.value;
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: _from, end: widget.value),
      duration: const Duration(milliseconds: 440),
      curve: Curves.easeOutCubic,
      onEnd: () { if (mounted) setState(() => _from = widget.value); },
      builder: (context, v, _) {
        return Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            // Slightly violet-tinted white — no longer a pure anonymous white
            color: const Color(0xFFF8F3FF).withValues(alpha: 0.88),
            border: Border.all(
              color: _P.violetSoft.withValues(alpha: 0.28),
              width: 0.9,
            ),
            boxShadow: [
              BoxShadow(
                color: _P.shadowBase.withValues(alpha: 0.10),
                blurRadius: 12,
                spreadRadius: 0,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                widget.icon,
                size: 14,
                // Richer icon color — was 72% alpha, now solid-ish
                color: _P.violetMid,
              ),
              const SizedBox(height: 6),
              Text(
                '+$v',
                maxLines: 1,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  letterSpacing: -0.5,
                  // Richer ink than plain black — has violet warmth
                  color: _P.inkMid,
                  height: 1.0,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 9.5,
                  letterSpacing: 0.0,
                  color: _P.inkFaint,
                  height: 1.15,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// _BoostingBadge — richer lavender fill, stronger glow, vivid dot
// ═══════════════════════════════════════════════════════════════════════════════

class _BoostingBadge extends StatelessWidget {
  const _BoostingBadge({required this.pulseT});

  final double pulseT;

  @override
  Widget build(BuildContext context) {
    final isDark = ProfileDarkGlass.isActive(context);
    final dotOpacity = (0.40 + 0.60 * pulseT).clamp(0.0, 1.0);
    final dotColor =
        isDark ? ProfileDarkGlass.accentLavender : _P.violetCore;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(100),
        gradient: isDark
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  ProfileDarkGlass.surfaceLift.withValues(alpha: 0.95),
                  ProfileDarkGlass.surfaceMid.withValues(alpha: 0.9),
                ],
              )
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFEEE3FF), Color(0xFFE4D8FA)],
              ),
        border: Border.all(
          color: isDark
              ? ProfileDarkGlass.glassBorder(0.14)
              : _P.violetSoft.withValues(alpha: 0.38),
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.purple : _P.violetShadow)
                .withValues(alpha: isDark ? 0.2 : 0.16),
            blurRadius: 14,
            spreadRadius: 0,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dotColor.withValues(alpha: dotOpacity),
              boxShadow: [
                BoxShadow(
                  color: dotColor.withValues(alpha: dotOpacity * 0.50),
                  blurRadius: 4,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
          const SizedBox(width: 5),
          Text(
            'BOOSTING',
            style: TextStyle(
              color: isDark
                  ? ProfileDarkGlass.accentLavender
                  : _P.violetDeep,
              fontSize: 7.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// _ExclusiveBadge — meU+ gate chip
// ═══════════════════════════════════════════════════════════════════════════════

class _ExclusiveBadge extends StatelessWidget {
  const _ExclusiveBadge();

  @override
  Widget build(BuildContext context) {
    final isDark = ProfileDarkGlass.isActive(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(100),
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : _P.violetGhost,
        border: Border.all(
          color: isDark
              ? ProfileDarkGlass.glassBorder(0.12)
              : _P.violetSoft.withValues(alpha: 0.32),
          width: 0.9,
        ),
      ),
      child: Text(
        'meU+ Exclusive',
        style: TextStyle(
          color: isDark ? ProfileDarkGlass.accentLavender : _P.violetCore,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
          height: 1.0,
        ),
      ),
    );
  }
}