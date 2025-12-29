import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_routes.dart';
import '../../../shared/services/match_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/services/chat_service.dart';
import '../../chats/screens/chat_detail_screen.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../profile/models/profile_model.dart';

class MatchesScreen extends StatelessWidget {
  const MatchesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final matchService = MatchService();
    final userService = UserService();
    final chatService = ChatService();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Matches'),
      ),
      body: SafeArea(
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: matchService.getMatchedUsersWithTimestamp(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              // Fail safe: fallback to current UI without crash
              try {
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
              } catch (e) {
                return const Center(child: Text('Unable to load matches'));
              }
            }

            final matches = snapshot.data ?? [];

            if (matches.isEmpty) {
              return const AppEmptyState(
                icon: Icons.auto_awesome_rounded,
                title: "No matches yet",
                subtitle:
                    "When you and someone like each other, chat unlocks here.",
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              itemCount: matches.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final match = matches[index];
                final matchedUid = match['userId'] as String?;
                
                if (matchedUid == null) {
                  return const SizedBox.shrink();
                }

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
                      child: StreamBuilder<String?>(
                        stream: chatService.getLastMessage(matchedUid),
                        builder: (context, messageSnapshot) {
                          final lastMessage = messageSnapshot.data;
                          final hasChat = lastMessage != null && lastMessage.isNotEmpty;

                          return ListTile(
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
                            subtitle: hasChat
                                ? Text(
                                    lastMessage,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  )
                                : null,
                            trailing: StreamBuilder<bool>(
                              stream: chatService.hasSayHiBeenSent(matchedUid),
                              builder: (context, sayHiSnapshot) {
                                final hasSayHi = sayHiSnapshot.data ?? false;
                                
                                if (hasChat || hasSayHi) {
                                  return const Icon(Icons.chevron_right_rounded);
                                }
                                
                                return _SayHiButton(
                                  matchedUid: matchedUid,
                                  profile: profile,
                                );
                              },
                            ),
                            onTap: () {
                              Navigator.pushNamed(
                                context,
                                AppRoutes.chatDetail,
                                arguments: ChatDetailArgs(profile: profile),
                              );
                            },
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

/// Say Hi button widget
/// Sends auto message "Hey 👋 nice to match with you!" on tap
/// Prevents spam, updates UI after sending
class _SayHiButton extends StatefulWidget {
  const _SayHiButton({
    required this.matchedUid,
    required this.profile,
  });

  final String matchedUid;
  final AmityProfile profile;

  @override
  State<_SayHiButton> createState() => _SayHiButtonState();
}

class _SayHiButtonState extends State<_SayHiButton> {
  final ChatService _chatService = ChatService();
  bool _isSending = false;
  bool _hasSent = false;

  /// Phase-2: Enhanced Say Hi with retry logic and better error handling
  Future<void> _handleSayHi() async {
    if (_isSending || _hasSent) return;

    setState(() {
      _isSending = true;
    });

    // Retry logic: attempt up to 2 times with exponential backoff
    int attempts = 0;
    const maxAttempts = 2;
    bool success = false;

    while (attempts < maxAttempts && !success) {
      try {
        success = await _chatService.sendSayHi(widget.matchedUid)
            .timeout(const Duration(seconds: 10), onTimeout: () => false);
        
        if (success) {
          break; // Success, exit retry loop
        }
      } catch (e) {
        // Continue to retry on error
      }
      
      attempts++;
      if (attempts < maxAttempts) {
        // Exponential backoff: wait 500ms, 1000ms
        await Future.delayed(Duration(milliseconds: 500 * attempts));
      }
    }

    if (mounted) {
      setState(() {
        _hasSent = success;
        _isSending = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasSent) {
      return Chip(
        label: const Text('Hi Sent ✓'),
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 4,
        ),
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      );
    }

    return InkWell(
      onTap: _isSending ? null : _handleSayHi,
      borderRadius: BorderRadius.circular(20),
      child: Chip(
        label: _isSending
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                ),
              )
            : const Text('Say Hi 👋'),
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 4,
        ),
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}


