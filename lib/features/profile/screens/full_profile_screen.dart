import 'package:flutter/material.dart';

import '../../../core/state/social_state.dart';
import '../../../core/constants/app_ui.dart';
import '../models/profile_model.dart';

class FullProfileArgs {
  const FullProfileArgs({required this.profile});

  final AmityProfile profile;
}

class FullProfileScreen extends StatefulWidget {
  const FullProfileScreen({super.key, required this.args});

  final FullProfileArgs args;

  @override
  State<FullProfileScreen> createState() => _FullProfileScreenState();
}

class _FullProfileScreenState extends State<FullProfileScreen> {
  int _activePhotoIndex = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = widget.args.profile;
    final heroTag = 'profile-photo-${profile.id}';
    final expandedHeight =
        (MediaQuery.sizeOf(context).height * 0.55).clamp(360, 520).toDouble();

    return AnimatedBuilder(
      animation: socialState,
      builder: (context, _) {
        final liked = socialState.isLiked(profile.id);
        final passed = socialState.isPassed(profile.id);
        final matched = socialState.isMatched(profile.id);

        return Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: expandedHeight,
                title: Text(profile.name),
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      PageView.builder(
                        itemCount: profile.photos.length,
                        onPageChanged: (i) =>
                            setState(() => _activePhotoIndex = i),
                        itemBuilder: (context, index) {
                          final url = profile.photos[index];
                          if (url.trim().isEmpty) {
                            final placeholder = Container(
                              color: theme
                                  .colorScheme.surfaceContainerHighest,
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.person_rounded,
                                size: 64,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            );
                            return index == 0
                                ? Hero(tag: heroTag, child: placeholder)
                                : placeholder;
                          }
                          final image = Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: theme
                                  .colorScheme.surfaceContainerHighest,
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.broken_image_rounded,
                                size: 56,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          );
                          return index == 0 ? Hero(tag: heroTag, child: image) : image;
                        },
                      ),
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 13),
                                Colors.black.withValues(alpha: 140),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile.name,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${profile.branch} • ${profile.year}',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: Colors.white.withValues(alpha: 235),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _DotsIndicator(
                              count: profile.photos.length,
                              activeIndex: _activePhotoIndex,
                              activeColor: Colors.white,
                              inactiveColor: Colors.white.withValues(alpha: 89),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Bio',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                profile.bio,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (profile.interests.isNotEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Interests',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: profile.interests
                                      .map((e) => Chip(label: Text(e)))
                                      .toList(growable: false),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (matched) ...[
                        const SizedBox(height: 14),
                        Card(
                          color: theme.colorScheme.primaryContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.favorite_rounded,
                                  color: theme.colorScheme.onPrimaryContainer,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Mutual match unlocked. Open chat from the Match tab.',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: theme.colorScheme.onPrimaryContainer,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: (liked || passed)
                          ? null
                          : () {
                              socialState.pass(profile);
                              Navigator.of(context).pop();
                            },
                      icon: const Icon(Icons.close_rounded),
                      label: Text(passed ? 'Passed' : 'Pass'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: (liked || passed)
                          ? null
                          : () {
                              socialState.like(profile);
                              final isNowMatch = socialState.isMatched(profile.id);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isNowMatch ? 'It’s a match!' : 'Liked',
                                  ),
                                ),
                              );
                              Navigator.of(context).pop();
                            },
                      icon: const Icon(Icons.favorite_rounded),
                      label: Text(liked ? 'Liked' : 'Like'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DotsIndicator extends StatelessWidget {
  const _DotsIndicator({
    required this.count,
    required this.activeIndex,
    required this.activeColor,
    required this.inactiveColor,
  });

  final int count;
  final int activeIndex;
  final Color activeColor;
  final Color inactiveColor;

  @override
  Widget build(BuildContext context) {
    if (count <= 1) return const SizedBox.shrink();
    return Row(
      children: List.generate(
        count,
        (i) => AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.only(right: 6),
          width: i == activeIndex ? 20 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: i == activeIndex ? activeColor : inactiveColor,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
  }
}


