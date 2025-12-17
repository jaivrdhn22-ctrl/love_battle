import 'package:flutter/material.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/data/dummy_data.dart';
import '../../../core/state/social_state.dart';
import '../../../core/state/user_state.dart';
import '../../profile/models/profile_model.dart';
import '../../profile/screens/full_profile_screen.dart';
import '../../../shared/widgets/app_empty_state.dart';

class InterestsScreen extends StatelessWidget {
  const InterestsScreen({super.key});

  List<AmityProfile> _poolForGender(String gender) =>
      gender.toLowerCase() == 'female' ? kMaleProfiles : kFemaleProfiles;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Interest'),
      ),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: socialState,
          builder: (context, _) {
            final pool = _poolForGender(currentGender);
            final liked = pool
                .where((p) => socialState.likedIds.contains(p.id))
                .toList(growable: false);

            if (liked.isEmpty) {
              return const AppEmptyState(
                icon: Icons.favorite_rounded,
                title: 'No likes yet',
                subtitle:
                    'Profiles you like will be saved here so you can revisit them anytime.',
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              itemCount: liked.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final p = liked[index];
                final avatarUrl = p.primaryPhotoUrl.trim();
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      radius: 22,
                      backgroundImage:
                          avatarUrl.isEmpty ? null : NetworkImage(avatarUrl),
                      child: avatarUrl.isEmpty
                          ? const Icon(Icons.person_rounded)
                          : null,
                    ),
                    title: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${p.branch} • ${p.year}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.pushNamed(
                        context,
                        AppRoutes.profile,
                        arguments: FullProfileArgs(profile: p),
                      );
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}


