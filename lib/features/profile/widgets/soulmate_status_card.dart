import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../shared/services/auth_service.dart';
import '../../premium/services/premium_service.dart';
import '../../soulmate/services/soulmate_guess_service.dart';

/// Loads the live Firestore snapshot for UI display only (same path as
/// [SoulmateGuessService]). Does not change eligibility rules.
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
  const SoulmateStatusCard({
    super.key,
    this.onPlayTap,
  });

  final VoidCallback? onPlayTap;

  @override
  State<SoulmateStatusCard> createState() => SoulmateStatusCardState();
}

class SoulmateStatusCardState extends State<SoulmateStatusCard>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final SoulmateGuessService _guessService = SoulmateGuessService();

  Timer? _countdownTimer;

  bool _loading = true;
  bool _eligible = false;
  SoulmateGameState _gameState = SoulmateGameState();
  bool _inCooldown = false;

  late final AnimationController _glowController;
  late final Animation<double> _glowOpacity;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat(reverse: true);
    _glowOpacity = Tween<double>(begin: 0.16, end: 0.34).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );
    _loadState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadState();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _glowController.dispose();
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

  Future<void> refreshState() async {
    await _loadState();
  }

  String get _cooldownLabel {
    final until = _gameState.cooldownUntil;
    if (until == null) return '';
    return _formatCooldownHm(until);
  }

  bool get _premiumHasActiveGuesses =>
      PremiumService.instance.isPremium &&
      PremiumService.instance.soulmateGuessesLeft > 0;

  /// Free-tier copy uses Firestore game state only; service eligibility is
  /// not the same as "free guesses remaining" and must not drive this UI.
  bool get _freeUserHasFreeGuessRemaining =>
      !_inCooldown && _gameState.attemptsUsed == 0;

  String _heroLine(bool isPremium, int premiumGuessesLeft) {
    if (!isPremium) {
      if (_freeUserHasFreeGuessRemaining) return '1 Guess Left';
      return 'Next guess in';
    }
    if (_premiumHasActiveGuesses) {
      return '$premiumGuessesLeft premium guesses left';
    }
    if (_freeUserHasFreeGuessRemaining) return '1 Guess Left';
    return 'Next guess in';
  }

  String? _subtitle(bool isPremium, int premiumGuessesLeft) {
    if (!isPremium) return null;
    if (_premiumHasActiveGuesses) return null;
    if (_eligible && premiumGuessesLeft == 0 && _gameState.attemptsUsed == 0) {
      return 'Your cycle guess is ready';
    }
    if (!_eligible && premiumGuessesLeft == 0 && !_inCooldown) {
      return 'Monthly reset pending';
    }
    if (_inCooldown) return 'Cycle on cooldown';
    return null;
  }

  String _statusDetail(bool isPremium, int premiumGuessesLeft) {
    if (!isPremium) {
      if (_freeUserHasFreeGuessRemaining) {
        return 'Your soulmate window is open now';
      }
      if (_inCooldown) {
        return 'Synced to the cooldown saved on your profile.';
      }
      return 'Check back soon for your next soulmate moment.';
    }
    if (_premiumHasActiveGuesses) {
      return 'Your soulmate window is open now';
    }
    // Premium with premium guesses exhausted: cycle/cooldown copy only (never _eligible).
    if (premiumGuessesLeft == 0) {
      if (_inCooldown) {
        return 'Synced to the cooldown saved on your profile.';
      }
      return 'Extra guesses refresh on your monthly premium reset.';
    }
    return 'Check back soon for your next soulmate moment.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final isPremium = PremiumService.instance.isPremium;
    final premiumGuessesLeft = PremiumService.instance.soulmateGuessesLeft;
    final subtitle = _subtitle(isPremium, premiumGuessesLeft);
    final showCooldownChrome = _inCooldown && !_premiumHasActiveGuesses;
    final canPlaySoulmate = isPremium
        ? (_premiumHasActiveGuesses ||
            (!_premiumHasActiveGuesses && _eligible))
        : _freeUserHasFreeGuessRemaining;

    return AnimatedBuilder(
      animation: _glowController,
      builder: (context, child) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: theme.brightness == Brightness.dark
                  ? const [Color(0xFF2C2442), Color(0xFF1C1832), Color(0xFF151422)]
                  : const [Color(0xFFFFF7FB), Color(0xFFF8EFFF), Color(0xFFF1EEFF)],
            ),
            border: Border.all(
              color: theme.brightness == Brightness.dark
                  ? Colors.white.withValues(alpha: 0.13)
                  : const Color(0xFFFFFFFF),
            ),
            boxShadow: [
              BoxShadow(
                color: theme.brightness == Brightness.dark
                    ? Colors.black.withValues(alpha: 0.34)
                    : const Color(0xFFDAB8F0).withValues(alpha: 0.28),
                blurRadius: 30,
                offset: const Offset(0, 14),
              ),
              BoxShadow(
                color: const Color(0xFFE5B5FF).withValues(alpha: _glowOpacity.value),
                blurRadius: 44,
                spreadRadius: 2,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: child,
        );
      },
      child: _loading
          ? const SizedBox(
              height: 112,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFFB6CA), Color(0xFFDAB6FF)],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFFB6CA).withValues(alpha: 0.36),
                            blurRadius: 16,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Soulmate Destiny',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'One meaningful match, paced by your real play window.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: onSurface.withValues(alpha: 0.68),
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _heroLine(isPremium, premiumGuessesLeft),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: onSurface,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.1,
                  ),
                ),
                if (showCooldownChrome) ...[
                  const SizedBox(height: 6),
                  Text(
                    _cooldownLabel,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: const Color(0xFFFFD2E2),
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
                if (subtitle != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: onSurface.withValues(alpha: 0.72),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 320),
                  opacity: 0.95,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.26),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFE7C2FF).withValues(alpha: 0.2),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Icon(
                          showCooldownChrome
                              ? Icons.hourglass_top_rounded
                              : Icons.play_circle_fill_rounded,
                          size: 18,
                          color: showCooldownChrome
                              ? const Color(0xFFE9C6FF)
                              : const Color(0xFFFFB9CC),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _statusDetail(isPremium, premiumGuessesLeft),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: onSurface.withValues(alpha: 0.84),
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed:
                        canPlaySoulmate ? widget.onPlayTap : null,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: const Color(0xFFBC8DFF),
                      disabledBackgroundColor:
                          theme.colorScheme.onSurface.withValues(alpha: 0.12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      canPlaySoulmate
                          ? 'Play Soulmate Game'
                          : 'Await Next Destiny Window',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.25,
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
