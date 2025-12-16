import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text.dart';

/// Simple in-memory Amity profile model used for Phase-1 dummy data.
class AmityProfile {
  const AmityProfile({
    required this.id,
    required this.name,
    required this.branch,
    required this.year,
    required this.imageUrl,
    required this.bio,
    this.isRecommended = false,
  });

  final String id;
  final String name;
  final String branch;
  final String year;
  final String imageUrl;
  final String bio;
  final bool isRecommended;
}

/// Hardcoded dummy male profiles for Phase-1.
const List<AmityProfile> kMaleProfiles = [
  AmityProfile(
    id: '1',
    name: 'Arjun Mehta',
    branch: 'B.Tech CSE',
    year: '3rd Year',
    imageUrl:
        'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
    bio: 'Coding, coffee and late-night campus walks. Looking for good vibes.',
    isRecommended: true,
  ),
  AmityProfile(
    id: '2',
    name: 'Rahul Verma',
    branch: 'BBA',
    year: '2nd Year',
    imageUrl:
        'https://images.pexels.com/photos/3777948/pexels-photo-3777948.jpeg',
    bio: 'Hoops, hip-hop and hanging out at the food court.',
    isRecommended: true,
  ),
  AmityProfile(
    id: '3',
    name: 'Kunal Singh',
    branch: 'B.Tech ECE',
    year: '4th Year',
    imageUrl:
        'https://images.pexels.com/photos/220453/pexels-photo-220453.jpeg',
    bio: 'Techie by day, guitarist by night. Let’s talk music & movies.',
    isRecommended: true,
  ),
  AmityProfile(
    id: '4',
    name: 'Rohan Gupta',
    branch: 'BCA',
    year: '1st Year',
    imageUrl:
        'https://images.pexels.com/photos/2379004/pexels-photo-2379004.jpeg',
    bio: 'New on campus. Exploring everything, including LoveBattle.',
  ),
  AmityProfile(
    id: '5',
    name: 'Aditya Jain',
    branch: 'B.Com (Hons)',
    year: '3rd Year',
    imageUrl:
        'https://images.pexels.com/photos/3153201/pexels-photo-3153201.jpeg',
    bio: 'Finance nerd with a soft spot for sunsets at the hostel terrace.',
  ),
  AmityProfile(
    id: '6',
    name: 'Varun Rao',
    branch: 'MBA',
    year: '1st Year',
    imageUrl:
        'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
    bio: 'Case studies, chai and conversations that last all night.',
  ),
];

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
                          ? 'Browse verified Amity profiles curated just for you.'
                          : 'Swipe through verified Amity profiles. Chat unlocks later.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (_isFemale)
                      _FemaleHomeSection(
                        profiles: kMaleProfiles,
                      )
                    else
                      _MaleHomeSection(
                        profiles: kMaleProfiles,
                      ),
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
  const _FemaleHomeSection({
    required this.profiles,
  });

  final List<AmityProfile> profiles;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recommended =
        profiles.where((p) => p.isRecommended).toList(growable: false);
    final others =
        profiles.where((p) => !p.isRecommended).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Recommended for you',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Handpicked Amity men based on early-interest signals.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        _ProfilesGrid(
          profiles: recommended,
        ),
        const SizedBox(height: 24),
        Text(
          'All Verified Profiles',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Browse all other verified Amity male profiles.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        _ProfilesGrid(
          profiles: others,
        ),
      ],
    );
  }
}

class _ProfilesGrid extends StatelessWidget {
  const _ProfilesGrid({required this.profiles});

  final List<AmityProfile> profiles;

  @override
  Widget build(BuildContext context) {
    if (profiles.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          'Profiles are still being verified. Check back soon.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 0.68,
      ),
      itemCount: profiles.length,
      itemBuilder: (context, index) {
        final profile = profiles[index];
        return _ProfileGridCard(profile: profile);
      },
    );
  }
}

class _ProfileGridCard extends StatelessWidget {
  const _ProfileGridCard({required this.profile});

  final AmityProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        Navigator.pushNamed(
          context,
          '/profile',
          arguments: profile,
        );
      },
      child: Card(
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Ink.image(
                    image: NetworkImage(profile.imageUrl),
                    fit: BoxFit.cover,
                  ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withOpacity(0.05),
                          Colors.black.withOpacity(0.45),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 8,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${profile.branch} • ${profile.year}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white.withOpacity(0.9),
                          ),
                        ),
                      ],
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

class _MaleHomeSection extends StatefulWidget {
  const _MaleHomeSection({required this.profiles});

  final List<AmityProfile> profiles;

  @override
  State<_MaleHomeSection> createState() => _MaleHomeSectionState();
}

class _MaleHomeSectionState extends State<_MaleHomeSection> {
  int _currentIndex = 0;

  void _handleAction(bool liked) {
    if (!mounted) return;

    if (liked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chat unlocks later in LoveBattle Phase‑2.'),
        ),
      );
    }

    if (_currentIndex < widget.profiles.length - 1) {
      setState(() {
        _currentIndex++;
      });
    } else {
      setState(() {
        _currentIndex = widget.profiles.length;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (widget.profiles.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: Text(
          'Profiles will appear here once verified.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      );
    }

    final hasMore = _currentIndex < widget.profiles.length;
    final AmityProfile? activeProfile =
        hasMore ? widget.profiles[_currentIndex] : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Swipe to explore',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Like or pass. Matches and chat unlock in a later phase.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 420,
          child: hasMore && activeProfile != null
              ? Center(
                  child: Dismissible(
                    key: ValueKey(activeProfile.id),
                    direction: DismissDirection.horizontal,
                    onDismissed: (direction) {
                      final liked =
                          direction == DismissDirection.endToStart ? false : true;
                      _handleAction(liked);
                    },
                    child: _SwipeCard(profile: activeProfile),
                  ),
                )
              : Center(
                  child: Text(
                    'You’ve seen all profiles for now.\nNew drops arrive soon.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 16),
        if (hasMore && activeProfile != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _ActionButton(
                icon: Icons.close_rounded,
                color: Colors.white,
                background: Colors.grey.shade800,
                onTap: () => _handleAction(false),
              ),
              _ActionButton(
                icon: Icons.favorite_rounded,
                color: Colors.white,
                background: AppColors.primary,
                onTap: () => _handleAction(true),
              ),
            ],
          ),
      ],
    );
  }
}

class _SwipeCard extends StatelessWidget {
  const _SwipeCard({required this.profile});

  final AmityProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(28),
      onTap: () {
        Navigator.pushNamed(
          context,
          '/profile',
          arguments: profile,
        );
      },
      child: Card(
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: Ink.image(
                image: NetworkImage(profile.imageUrl),
                fit: BoxFit.cover,
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withOpacity(0.1),
                      Colors.black.withOpacity(0.65),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          profile.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${profile.branch} • ${profile.year}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withOpacity(0.9),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    profile.bio,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white.withOpacity(0.9),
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

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.color,
    required this.background,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 40,
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: background,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.18),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Icon(
          icon,
          color: color,
          size: 32,
        ),
      ),
    );
  }
}