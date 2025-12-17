import 'package:flutter/material.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/data/dummy_data.dart';
import '../../../core/state/social_state.dart';
import '../../../core/state/user_state.dart';
import '../../chats/screens/chat_detail_screen.dart';
import '../../profile/models/profile_model.dart';
import '../../../shared/widgets/app_empty_state.dart';

class MatchesScreen extends StatelessWidget {
  const MatchesScreen({super.key});

  List<AmityProfile> _poolForGender(String gender) =>
      gender.toLowerCase() == 'female' ? kMaleProfiles : kFemaleProfiles;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Match'),
      ),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: socialState,
          builder: (context, _) {
            final pool = _poolForGender(currentGender);
            final matches = pool
                .where((p) => socialState.matchedIds.contains(p.id))
                .toList(growable: false);

            if (matches.isEmpty) {
              return const AppEmptyState(
                icon: Icons.auto_awesome_rounded,
                title: 'No matches yet',
                subtitle:
                    'When you and someone like each other, they’ll appear here.\nTry liking a few profiles first.',
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              itemCount: matches.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final p = matches[index];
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
                        AppRoutes.chatDetail,
                        arguments: ChatDetailArgs(profile: p),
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


