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
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 380;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: Theme.of(context).brightness == Brightness.dark
                  ? const [Color(0xFF2A2143), Color(0xFF1D1936), Color(0xFF161523)]
                  : const [Color(0xFFFFF7FC), Color(0xFFF4EFFF), Color(0xFFEFF2FF)],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFC8A8FF).withValues(alpha: 0.34),
                blurRadius: 34,
                spreadRadius: 1,
                offset: const Offset(0, 14),
              ),
              BoxShadow(
                color: const Color(0xFFFFCADF).withValues(alpha: 0.22),
                blurRadius: 44,
                spreadRadius: 1,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isPremium ? 'Premium Suite' : 'Unlock Premium Romance',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                _isPremium
                    ? 'Your elevated tools are active and ready.'
                    : 'Step into enhanced visibility, deeper discovery, and exclusive moments.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.74),
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                    ),
              ),
              const SizedBox(height: 16),
              if (isCompact)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _PremiumPanel(
                      title: 'meU+',
                      subtitle: _isPremium
                          ? 'Your premium status is active'
                          : 'Unlock premium destiny controls',
                      gradient: const [Color(0xFFFFB5CF), Color(0xFFD5A8FF)],
                      chips: [
                        'Guesses $_guessesLeft',
                        'Sparks $_sparksLeft',
                        'Boosts $_boostsLeft',
                      ],
                      cta: _isPremium ? 'Manage meU+' : 'Upgrade to meU+',
                      onTap: widget.onMeUPlusTap,
                      emphasized: !_isPremium,
                    ),
                    const SizedBox(height: 12),
                    _PremiumPanel(
                      title: 'meU Exclusive',
                      subtitle:
                          'Curated elite experiences and rare visibility drops.',
                      gradient: const [Color(0xFFFFD7A0), Color(0xFFFF9FB8)],
                      chips: const [
                        'Exclusive Drops',
                        'Priority Exposure',
                        'VIP Layer',
                      ],
                      cta: 'Explore Exclusive',
                      onTap: widget.onExclusiveTap,
                    ),
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _PremiumPanel(
                        title: 'meU+',
                        subtitle: _isPremium
                            ? 'Your premium status is active'
                            : 'Unlock premium destiny controls',
                        gradient: const [Color(0xFFFFB5CF), Color(0xFFD5A8FF)],
                        chips: [
                          'Guesses $_guessesLeft',
                          'Sparks $_sparksLeft',
                          'Boosts $_boostsLeft',
                        ],
                        cta: _isPremium ? 'Manage meU+' : 'Upgrade to meU+',
                        onTap: widget.onMeUPlusTap,
                        emphasized: !_isPremium,
                      ),
                    ),
                    Container(
                      width: 1,
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      color: Colors.white.withValues(alpha: 0.22),
                    ),
                    Expanded(
                      child: _PremiumPanel(
                        title: 'meU Exclusive',
                        subtitle:
                            'Curated elite experiences and rare visibility drops.',
                        gradient: const [Color(0xFFFFD7A0), Color(0xFFFF9FB8)],
                        chips: const [
                          'Exclusive Drops',
                          'Priority Exposure',
                          'VIP Layer',
                        ],
                        cta: 'Explore Exclusive',
                        onTap: widget.onExclusiveTap,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

class _PremiumPanel extends StatelessWidget {
  const _PremiumPanel({
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.chips,
    required this.cta,
    this.onTap,
    this.emphasized = false,
  });

  final String title;
  final String subtitle;
  final List<Color> gradient;
  final List<String> chips;
  final String cta;
  final VoidCallback? onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: Colors.white.withValues(alpha: 0.09),
        border: Border.all(
          color: emphasized
              ? Colors.white.withValues(alpha: 0.34)
              : Colors.white.withValues(alpha: 0.24),
        ),
        boxShadow: [
          BoxShadow(
            color: emphasized
                ? const Color(0xFFFFBFD6).withValues(alpha: 0.24)
                : Colors.black.withValues(alpha: 0.08),
            blurRadius: emphasized ? 24 : 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: LinearGradient(colors: gradient),
                ),
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.26,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.84),
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: chips
                    .map(
                      (chip) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: Colors.white.withValues(alpha: 0.14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Text(
                          chip,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: onTap,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    backgroundColor: gradient.last,
                    foregroundColor: Colors.white,
                    elevation: emphasized ? 2 : 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    cta,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
      ),
    );
  }
}
