import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_text.dart';
import '../../../core/state/user_state.dart';
import '../../profile/models/profile_model.dart';
import '../../profile/screens/profile_screen.dart';

/// Hardcoded dummy male profiles for Phase-1 (shown to female users).
const List<AmityProfile> kMaleProfiles = [
  AmityProfile(
    id: '1',
    name: 'Arjun Mehta',
    branch: 'B.Tech CSE',
    year: '3rd Year',
    imageUrl:
        'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
    bio: 'Coding, coffee and late-night campus walks. Looking for good vibes.',
    interests: ['Coding', 'Coffee', 'Night walks'],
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
    interests: ['Basketball', 'Hip-hop', 'Food court'],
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
    interests: ['Guitar', 'Movies', 'Tech'],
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
    interests: ['Exploring', 'Photography'],
  ),
  AmityProfile(
    id: '5',
    name: 'Aditya Jain',
    branch: 'B.Com (Hons)',
    year: '3rd Year',
    imageUrl:
        'https://images.pexels.com/photos/3153201/pexels-photo-3153201.jpeg',
    bio: 'Finance nerd with a soft spot for sunsets at the hostel terrace.',
    interests: ['Finance', 'Sunsets', 'Reading'],
  ),
  AmityProfile(
    id: '6',
    name: 'Varun Rao',
    branch: 'MBA',
    year: '1st Year',
    imageUrl:
        'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
    bio: 'Case studies, chai and conversations that last all night.',
    interests: ['Case studies', 'Chai', 'Conversations'],
  ),
];

/// Hardcoded dummy female profiles for Phase-1 (shown to male users).
const List<AmityProfile> kFemaleProfiles = [
  AmityProfile(
    id: 'f1',
    name: 'Aisha Kapoor',
    branch: 'B.Tech CSE',
    year: '2nd Year',
    imageUrl:
        'https://images.pexels.com/photos/415829/pexels-photo-415829.jpeg',
    bio: 'Designing apps, doodling in class, vibing to indie playlists.',
    interests: ['Design', 'Indie music', 'Doodling'],
    isRecommended: true,
  ),
  AmityProfile(
    id: 'f2',
    name: 'Meera Chauhan',
    branch: 'BBA',
    year: '3rd Year',
    imageUrl:
        'https://images.pexels.com/photos/733872/pexels-photo-733872.jpeg',
    bio: 'Case competitions by day, K-dramas by night.',
    interests: ['Case comps', 'K-dramas', 'Coffee'],
    isRecommended: true,
  ),
  AmityProfile(
    id: 'f3',
    name: 'Naina Bhatia',
    branch: 'BA Psychology',
    year: '1st Year',
    imageUrl:
        'https://images.pexels.com/photos/774909/pexels-photo-774909.jpeg',
    bio: 'People watcher, book lover, always up for campus walks.',
    interests: ['Books', 'Campus walks', 'People watching'],
    isRecommended: true,
  ),
  AmityProfile(
    id: 'f4',
    name: 'Riya Sharma',
    branch: 'B.Tech ECE',
    year: '4th Year',
    imageUrl:
        'https://images.pexels.com/photos/1130626/pexels-photo-1130626.jpeg',
    bio: 'Robotics club lead and chai connoisseur.',
    interests: ['Robotics', 'Chai', 'Music'],
  ),
  AmityProfile(
    id: 'f5',
    name: 'Sanya Malik',
    branch: 'MBA',
    year: '1st Year',
    imageUrl:
        'https://images.pexels.com/photos/2381069/pexels-photo-2381069.jpeg',
    bio: 'Brand strategy geek, loves campus fests.',
    interests: ['Branding', 'Campus fests', 'Dance'],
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

  void _openProfile(
    BuildContext context,
    AmityProfile profile, {
    bool editable = false,
    bool isSelf = false,
  }) {
    Navigator.pushNamed(
      context,
      AppRoutes.profile,
      arguments: ProfileScreenArgs(
        profile: profile,
        isEditable: editable,
        isSelf: isSelf,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profilesSource = _isFemale ? kMaleProfiles : kFemaleProfiles;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppText.home),
        centerTitle: true,
        actions: [
          ValueListenableBuilder<AmityProfile>(
            valueListenable: userProfileNotifier,
            builder: (context, profile, _) {
              return Padding(
                padding: const EdgeInsets.only(right: 16),
                child: InkWell(
                  onTap: () => _openProfile(
                    context,
                    profile,
                    editable: true,
                    isSelf: true,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.primaryLight,
                    backgroundImage: NetworkImage(profile.imageUrl),
                    child:
                        profile.imageUrl.isEmpty ? const Icon(Icons.person) : null,
                  ),
                ),
              );
            },
          ),
        ],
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
                    ValueListenableBuilder<AmityProfile>(
                      valueListenable: userProfileNotifier,
                      builder: (context, profile, _) {
                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: () => _openProfile(
                                  context,
                                  profile,
                                  editable: true,
                                  isSelf: true,
                                ),
                                child: CircleAvatar(
                                  radius: 26,
                                  backgroundColor: AppColors.primaryLight,
                                  backgroundImage: NetworkImage(profile.imageUrl),
                                  child: profile.imageUrl.isEmpty
                                      ? const Icon(Icons.person)
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      profile.name.isNotEmpty
                                          ? profile.name
                                          : 'Your profile',
                                      style:
                                          theme.textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${profile.branch} • ${profile.year}',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryLight.withOpacity(0.6),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _isFemale ? Icons.female : Icons.male,
                                      size: 16,
                                      color: AppColors.primaryDark,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      _formattedGender,
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        color: AppColors.primaryDark,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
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
                        profiles: profilesSource,
                        onProfileTap: (profile) => _openProfile(
                          context,
                          profile,
                          editable: false,
                        ),
                      )
                    else
                      _MaleHomeSection(
                        profiles: profilesSource,
                        onProfileTap: (profile) => _openProfile(
                          context,
                          profile,
                          editable: false,
                        ),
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
    required this.onProfileTap,
  });

  final List<AmityProfile> profiles;
  final ValueChanged<AmityProfile> onProfileTap;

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
        _HorizontalProfilesList(
          profiles: recommended,
          onProfileTap: onProfileTap,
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
          onProfileTap: onProfileTap,
        ),
      ],
    );
  }
}

class _HorizontalProfilesList extends StatelessWidget {
  const _HorizontalProfilesList({
    required this.profiles,
    required this.onProfileTap,
  });

  final List<AmityProfile> profiles;
  final ValueChanged<AmityProfile> onProfileTap;

  @override
  Widget build(BuildContext context) {
    if (profiles.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          'Recommendations will appear once profiles are curated.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
        ),
      );
    }

    return SizedBox(
      height: 240,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: profiles.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final profile = profiles[index];
          return SizedBox(
            width: 180,
            child: _ProfileGridCard(
              profile: profile,
              onTap: () => onProfileTap(profile),
            ),
          );
        },
      ),
    );
  }
}

class _ProfilesGrid extends StatelessWidget {
  const _ProfilesGrid({
    required this.profiles,
    required this.onProfileTap,
  });

  final List<AmityProfile> profiles;
  final ValueChanged<AmityProfile> onProfileTap;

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
        return _ProfileGridCard(
          profile: profile,
          onTap: () => onProfileTap(profile),
        );
      },
    );
  }
}

class _ProfileGridCard extends StatelessWidget {
  const _ProfileGridCard({
    required this.profile,
    required this.onTap,
  });

  final AmityProfile profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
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
                  Image.network(
                    profile.imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: AppColors.surface,
                      alignment: Alignment.center,
                      child: const Icon(Icons.person, size: 40),
                    ),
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
  const _MaleHomeSection({
    required this.profiles,
    required this.onProfileTap,
  });

  final List<AmityProfile> profiles;
  final ValueChanged<AmityProfile> onProfileTap;

  @override
  State<_MaleHomeSection> createState() => _MaleHomeSectionState();
}

class _MaleHomeSectionState extends State<_MaleHomeSection> {
  int _currentIndex = 0;

  void _handleAction(bool liked, AmityProfile profile) {
    if (!mounted) return;

    if (liked) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => _ChatPlaceholderScreen(profile: profile),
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
                      final liked = direction != DismissDirection.endToStart;
                      _handleAction(liked, activeProfile);
                    },
                    child: _SwipeCard(
                      profile: activeProfile,
                      onProfileTap: () => widget.onProfileTap(activeProfile),
                    ),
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
                onTap: () => _handleAction(false, activeProfile),
              ),
              _ActionButton(
                icon: Icons.favorite_rounded,
                color: Colors.white,
                background: AppColors.primary,
                onTap: () => _handleAction(true, activeProfile),
              ),
            ],
          ),
      ],
    );
  }
}

class _SwipeCard extends StatelessWidget {
  const _SwipeCard({
    required this.profile,
    required this.onProfileTap,
  });

  final AmityProfile profile;
  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(28),
      onTap: onProfileTap,
      child: Card(
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.network(
                profile.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: AppColors.surface,
                  alignment: Alignment.center,
                  child: const Icon(Icons.person, size: 48),
                ),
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

class _ChatPlaceholderScreen extends StatelessWidget {
  const _ChatPlaceholderScreen({required this.profile});

  final AmityProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chat (Coming Soon)'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundImage: NetworkImage(profile.imageUrl),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.name,
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${profile.branch} • ${profile.year}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mutual like unlocked',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Chats will go live in the next phase. We will keep this match ready for you.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Back to swiping'),
              ),
            ],
          ),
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