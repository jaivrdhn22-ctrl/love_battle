import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.gender});

  final String gender;

  bool get _isFemale => gender.toLowerCase() == 'female';

  String get _formattedGender {
    if (gender.isEmpty) return 'Unknown';
    final lower = gender.toLowerCase();
    return '${lower[0].toUpperCase()}${lower.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppText.home),
        centerTitle: true,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'LoveBattle · Amity University',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Hi $_formattedGender,',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isFemale
                          ? 'Female-first Phase-1 experience.'
                          : 'Limited Phase-1 experience. Female-first phase active.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (_isFemale)
                      const _FemaleHomeSection()
                    else
                      const _MaleHomeSection(),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FemaleHomeSection extends StatelessWidget {
  const _FemaleHomeSection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Your Phase-1 perks',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        const _FeatureCard(
          title: 'Discover Matches',
          description: 'Curated Amity profiles will appear here in upcoming drops.',
          icon: Icons.favorite_rounded,
        ),
        const SizedBox(height: 12),
        const _FeatureCard(
          title: 'Anonymous Likes',
          description: 'Like profiles quietly. We reveal mutual matches only.',
          icon: Icons.visibility_off_rounded,
        ),
        const SizedBox(height: 12),
        const _FeatureCard(
          title: 'Priority Visibility',
          description: 'As an early female member, you stay at the top of the queue.',
          icon: Icons.trending_up_rounded,
        ),
      ],
    );
  }
}

class _MaleHomeSection extends StatelessWidget {
  const _MaleHomeSection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Limited Phase-1 access',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        const _FeatureCard(
          title: 'Discover Matches',
          description: 'Locked for now. Unlocks as more Amity students join.',
          icon: Icons.favorite_border_rounded,
          locked: true,
        ),
        const SizedBox(height: 12),
        const _FeatureCard(
          title: 'Anonymous Likes',
          description: 'Locked until we balance male & female signups.',
          icon: Icons.visibility_off_rounded,
          locked: true,
        ),
        const SizedBox(height: 12),
        const _FeatureCard(
          title: 'Priority Visibility',
          description: 'Preview only. Visibility boosts arrive in later phases.',
          icon: Icons.lock_clock_rounded,
          locked: true,
        ),
        const SizedBox(height: 16),
        Text(
          'More features unlock when more students join.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.title,
    required this.description,
    required this.icon,
    this.locked = false,
  });

  final String title;
  final String description;
  final IconData icon;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Color baseColor = locked ? AppColors.surface : AppColors.primaryLight.withOpacity(0.5);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      elevation: 0,
      color: baseColor,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.9),
                shape: BoxShape.circle,
              ),
              child: Icon(
                locked ? Icons.lock_outline_rounded : icon,
                color: locked ? AppColors.textSecondary : AppColors.primaryDark,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.9),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}