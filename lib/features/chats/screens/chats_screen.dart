import 'package:flutter/material.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/data/dummy_data.dart';
import '../../../core/state/social_state.dart';
import '../../../core/state/user_state.dart';
import '../../profile/models/profile_model.dart';
import 'chat_detail_screen.dart';
import '../../../shared/widgets/app_empty_state.dart';

class ChatsScreen extends StatelessWidget {
  const ChatsScreen({super.key});

  List<AmityProfile> _poolForGender(String gender) =>
      gender.toLowerCase() == 'female' ? kMaleProfiles : kFemaleProfiles;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chat'),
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
                icon: Icons.chat_bubble_rounded,
                title: 'No chats yet',
                subtitle:
                    'Your conversations will show up here after you get a mutual match.',
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              itemCount: matches.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final p = matches[index];
                final thread = socialState.threadFor(p.id);
                final last = thread.isNotEmpty ? thread.last : null;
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
                      last?.text ?? 'Tap to start chatting',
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


