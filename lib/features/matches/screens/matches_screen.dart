import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_routes.dart';
import '../../../shared/services/match_service.dart';
import '../../../shared/services/user_service.dart';
import '../../chats/screens/chat_detail_screen.dart';
import '../../profile/models/profile_model.dart';
import '../../../shared/widgets/app_empty_state.dart';

class MatchesScreen extends StatelessWidget {
  const MatchesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final matchService = MatchService();
    final userService = UserService();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Matches'),
      ),
      body: SafeArea(
        child: StreamBuilder<List<String>>(
          stream: matchService.getMatchedUserIds(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Error loading matches',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () {},
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              );
            }

            final matchedUids = snapshot.data ?? [];

            if (matchedUids.isEmpty) {
              return const AppEmptyState(
                icon: Icons.auto_awesome_rounded,
                title: "No matches yet",
                subtitle:
                    "When you and someone like each other, chat unlocks here.",
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              itemCount: matchedUids.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final matchedUid = matchedUids[index];
                return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  future: FirebaseFirestore.instance
                      .collection('users')
                      .doc(matchedUid)
                      .get(),
                  builder: (context, userSnapshot) {
                    if (userSnapshot.connectionState == ConnectionState.waiting) {
                      return const Card(
                        child: ListTile(
                          leading: CircularProgressIndicator(),
                        ),
                      );
                    }

                    if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
                      return const SizedBox.shrink();
                    }

                    final profile =
                        userService.documentToProfile(userSnapshot.data!);
                    if (profile == null) {
                      return const SizedBox.shrink();
                    }

                    final avatarUrl = profile.primaryPhotoUrl.trim();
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
                          profile.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${profile.branch} • ${profile.year}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing:
                            const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          Navigator.pushNamed(
                            context,
                            AppRoutes.chatDetail,
                            arguments: ChatDetailArgs(profile: profile),
                          );
                        },
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}


