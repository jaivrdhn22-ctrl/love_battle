import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../shared/services/auth_service.dart';
import '../../premium/services/premium_service.dart';
import '../../soulmate/services/soulmate_guess_service.dart';
import 'profile_dark_glass.dart';

Future<SoulmateGameState> _readSoulmateGameStateForDisplay() async {
  final uid = AuthService().currentUser?.uid;
  if (uid == null) return SoulmateGameState();
  try {
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('soulmateGame')
        .doc('state')
        .get();
    return SoulmateGameState.fromFirestore(doc.data());
  } catch (_) {
    return SoulmateGameState();
  }
}

String _formatCooldownHm(DateTime until) {
  final now = DateTime.now();
  if (!until.isAfter(now)) return '0h 0m';
  var totalMinutes = until.difference(now).inMinutes;
  if (totalMinutes < 1) totalMinutes = 1;
  final h = totalMinutes ~/ 60;
  final m = totalMinutes % 60;
  if (h > 0) return '${h}h ${m}m';
  return '${m}m';
}

class SoulmateStatusCard extends StatefulWidget {
  const SoulmateStatusCard({super.key, this.onPlayTap});
  final VoidCallback? onPlayTap;

  @override
  State<SoulmateStatusCard> createState() => SoulmateStatusCardState();
}

class SoulmateStatusCardState extends State<SoulmateStatusCard>
    with WidgetsBindingObserver {
  final SoulmateGuessService _guessService = SoulmateGuessService();
  Timer? _countdownTimer;

  bool _loading = true;
  bool _eligible = false;
  SoulmateGameState _gameState = SoulmateGameState();
  bool _inCooldown = false;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _ensureCountdownTicker(bool active) {
    if (active) {
      _countdownTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        final until = _gameState.cooldownUntil;
        if (until == null || !DateTime.now().isBefore(until)) {
          _countdownTimer?.cancel();
          _countdownTimer = null;
          _loadState();
          return;
        }
        setState(() {});
      });
    } else {
      _countdownTimer?.cancel();
      _countdownTimer = null;
    }
  }

  Future<void> _loadState() async {
    final eligible = await _guessService.isEligible();
    final state = await _readSoulmateGameStateForDisplay();
    final now = DateTime.now();
    final until = state.cooldownUntil;
    final inCooldown = until != null && now.isBefore(until);

    if (!mounted) return;
    setState(() {
      _loading = false;
      _eligible = eligible;
      _gameState = state;
      _inCooldown = inCooldown;
    });
    final premiumHasActiveGuesses = PremiumService.instance.isPremium &&
        PremiumService.instance.soulmateGuessesLeft > 0;
    _ensureCountdownTicker(inCooldown && !premiumHasActiveGuesses);
  }

  Future<void> refreshState() async => _loadState();

  bool get _premiumHasActiveGuesses =>
      PremiumService.instance.isPremium &&
      PremiumService.instance.soulmateGuessesLeft > 0;

  bool get _freeUserHasFreeGuessRemaining =>
      !_inCooldown && _gameState.attemptsUsed == 0;

  bool get _canPlay {
    final isPremium = PremiumService.instance.isPremium;
    if (isPremium) {
      return _premiumHasActiveGuesses ||
          (!_premiumHasActiveGuesses && _eligible);
    }
    return _freeUserHasFreeGuessRemaining;
  }

  bool get _showCooldown => _inCooldown && !_premiumHasActiveGuesses;

  String get _statusLabel {
    if (_loading) return '...';
    if (_showCooldown) {
      final until = _gameState.cooldownUntil;
      if (until == null) return '';
      return _formatCooldownHm(until);
    }
    return 'Play now';
  }

  Color get _statusColor =>
      _showCooldown ? const Color(0xFFAA88EE) : const Color(0xFF8B5CF6);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _canPlay ? (_) => setState(() => _pressed = true) : null,
      onTapUp: _canPlay
          ? (_) {
              setState(() => _pressed = false);
              widget.onPlayTap?.call();
            }
          : null,
      onTapCancel: _canPlay ? () => setState(() => _pressed = false) : null,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: _UtilityTile(
          iconGradient: const [Color(0xFFE879F9), Color(0xFF7C3AED)],
          glowColor: const Color(0xFFBBA8FF),
          icon: Icons.auto_awesome_rounded,
          label: 'Soulmate',
          status: _statusLabel,
          statusColor: _statusColor,
        ),
      ),
    );
  }
}

// ── Compact utility tile shell (shared, package-private) ─────────────────────

class _UtilityTile extends StatelessWidget {
  const _UtilityTile({
    required this.iconGradient,
    required this.glowColor,
    required this.icon,
    required this.label,
    required this.status,
    required this.statusColor,
  });

  final List<Color> iconGradient;
  final Color glowColor;
  final IconData icon;
  final String label;
  final String status;
  final Color statusColor;

  @override
  Widget build(BuildContext context) {
    final isDark = ProfileDarkGlass.isActive(context);
    final labelColor =
        isDark ? ProfileDarkGlass.primaryText() : const Color(0xFF1A1A2E);
    final statusTint = isDark
        ? (statusColor == const Color(0xFFAA88EE)
            ? ProfileDarkGlass.accentLavender
            : ProfileDarkGlass.accentViolet)
        : statusColor;

    return SizedBox(
      height: 116,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: isDark
            ? ProfileDarkGlass.shell(
                borderRadius: BorderRadius.circular(22),
                purpleGlow: 0.12,
              )
            : BoxDecoration(
                color: const Color(0xFFF5F0FF),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: glowColor.withValues(alpha: 0.13),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
        child: Stack(
          clipBehavior: Clip.none,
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
                    color:
                        ProfileDarkGlass.accentViolet.withValues(alpha: 0.10),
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
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: _GlowIconOrb(
                    size: 54,
                    gradient: iconGradient,
                    glowColor: glowColor,
                    icon: icon,
                    isDark: isDark,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          letterSpacing: -0.3,
                          color: labelColor,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        status,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          letterSpacing: -0.1,
                          color: statusTint,
                          height: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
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
    this.isDark = false,
  });

  final double size;
  final List<Color> gradient;
  final Color glowColor;
  final IconData icon;
  final bool isDark;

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
            color: glowColor.withValues(alpha: isDark ? 0.22 : 0.16),
            blurRadius: isDark ? 20 : 16,
            offset: Offset(0, isDark ? 7 : 8),
          ),
          if (!isDark)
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