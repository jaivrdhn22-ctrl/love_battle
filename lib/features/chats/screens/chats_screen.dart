import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/chat_service.dart';
import '../../../shared/services/match_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/presence_indicator.dart';
import 'chat_detail_screen.dart';

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  late bool _currentUserShowOnlineStatus;
  bool _isLoadingPrivacySetting = true;

  @override
  void initState() {
    super.initState();
    _loadCurrentUserPrivacySetting();
  }

  Future<void> _loadCurrentUserPrivacySetting() async {
    try {
      // ✅ OPTION A: Get from SharedPreferences (most reliable)
      final prefs = await SharedPreferences.getInstance();
      _currentUserShowOnlineStatus = prefs.getBool('showOnlineStatus') ?? true;
      
      setState(() {
        _isLoadingPrivacySetting = false;
      });
    } catch (e) {
      // Fallback to default if there's an error
      setState(() {
        _currentUserShowOnlineStatus = true;
        _isLoadingPrivacySetting = false;
      });
    }
  }

  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inDays == 0) {
      final hour = timestamp.hour.toString().padLeft(2, '0');
      final minute = timestamp.minute.toString().padLeft(2, '0');
      return '$hour:$minute';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return days[timestamp.weekday - 1];
    } else {
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return '${months[timestamp.month - 1]} ${timestamp.day}';
    }
  }

  Future<void> _markChatAsRead(String currentUserId, String otherUserId) async {
    try {
      final chatRef = FirebaseFirestore.instance
          .collection('userChats')
          .doc(currentUserId)
          .collection('chats')
          .doc(otherUserId);
      
      await chatRef.set({
        'unreadCount': 0,
      }, SetOptions(merge: true));
    } catch (_) {
      // Silently fail
    }
  }

  @override
  Widget build(BuildContext context) {
    final chatService = ChatService();
    final userService = UserService();
    final matchService = MatchService();
    final authService = AuthService();
    final currentUserId = authService.currentUser?.uid ?? '';

    // Show loading while privacy setting is being loaded
    if (_isLoadingPrivacySetting) {
      return const Scaffold(
        backgroundColor: Color(0xFFFFF9F9),
        body: Center(
          child: CircularProgressIndicator(
            color: AppThemeKit.rosePink,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFFF9F9),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Chat',
              style: AppThemeKit.headlineSmall.copyWith(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
                color: const Color(0xFF2F2A2A),
              ),
            ),
            Text(
              'Your conversations',
              style: AppThemeKit.bodySmall.copyWith(
                color: const Color(0xFF8E8E93),
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFFFF9F9),
        elevation: 0,
      ),
      body: SafeArea(
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: chatService.getChats(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(
                  color: AppThemeKit.rosePink,
                ),
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Error loading chats',
                      style: AppThemeKit.bodyMedium.copyWith(
                        color: AppThemeKit.error,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: () {},
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              );
            }

            final chats = snapshot.data ?? [];

            if (chats.isEmpty) {
              return const AppEmptyState(
                icon: Icons.chat_bubble_rounded,
                title: 'No chats yet',
                subtitle:
                    'Your conversations will show up here after you get a mutual match.',
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
              itemCount: chats.length,
              separatorBuilder: (_, __) => const SizedBox(height: 24),
              itemBuilder: (context, index) {
                final chat = chats[index];
                final otherUserId = chat['otherUserId'] as String;
                final lastMessage = chat['lastMessage'] as String? ?? '';
                final unreadCount = chat['unreadCount'] as int? ?? 0;
                final lastMessageAt = (chat['lastMessageAt'] as Timestamp?)?.toDate();
                final isMatched = chat['isMatched'] == true;

                return _ChatListItem(
                  otherUserId: otherUserId,
                  lastMessage: lastMessage,
                  currentUserId: currentUserId,
                  unreadCount: unreadCount,
                  lastMessageAt: lastMessageAt,
                  isMatched: isMatched,
                  userService: userService,
                  matchService: matchService,
                  formatTimestamp: _formatTimestamp,
                  // ✅ PASS REAL PRIVACY VALUE - NOT HARCODED TRUE
                  currentUserShowOnlineStatus: _currentUserShowOnlineStatus,
                  onTap: () {
                    _markChatAsRead(currentUserId, otherUserId);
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

class _ChatListItem extends StatelessWidget {
  const _ChatListItem({
    required this.otherUserId,
    required this.lastMessage,
    required this.currentUserId,
    required this.unreadCount,
    required this.lastMessageAt,
    required this.isMatched,
    required this.userService,
    required this.matchService,
    required this.formatTimestamp,
    required this.currentUserShowOnlineStatus,
    required this.onTap,
  });

  final String otherUserId;
  final String lastMessage;
  final String currentUserId;
  final int unreadCount;
  final DateTime? lastMessageAt;
  final bool isMatched;
  final UserService userService;
  final MatchService matchService;
  final String Function(DateTime) formatTimestamp;
  final bool currentUserShowOnlineStatus;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(otherUserId)
          .snapshots(),
      builder: (context, userSnapshot) {
        if (userSnapshot.connectionState == ConnectionState.waiting && 
            !userSnapshot.hasData) {
          return Container(
            height: 76,
            decoration: BoxDecoration(
              color: AppThemeKit.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppThemeKit.rosePink,
              ),
            ),
          );
        }

        if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
          return const SizedBox.shrink();
        }

        final profile = userService.documentToProfile(userSnapshot.data!);
        if (profile == null) {
          return const SizedBox.shrink();
        }

        final avatarUrl = profile.primaryPhotoUrl.trim();

        return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  onTap();
                  Navigator.pushNamed(
                    context,
                    AppRoutes.chatDetail,
                    arguments: ChatDetailArgs(profile: profile),
                  );
                },
                borderRadius: BorderRadius.circular(22),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              image: avatarUrl.isNotEmpty
                                  ? DecorationImage(
                                      image: NetworkImage(avatarUrl),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                              color: avatarUrl.isEmpty
                                  ? AppThemeKit.surfaceVariant
                                  : null,
                            ),
                            child: avatarUrl.isEmpty
                                ? Icon(
                                    Icons.person_rounded,
                                    color: AppThemeKit.textDisabled,
                                    size: 28,
                                  )
                                : null,
                          ),
                          // ✅ FINAL CORRECT VERSION: Pass REAL privacy value
                          if (currentUserShowOnlineStatus)
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: PresenceIndicator(
                                userId: otherUserId,
                                showOnlineStatus: currentUserShowOnlineStatus,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    profile.name,
                                    style: AppThemeKit.bodyMedium.copyWith(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                      color: const Color(0xFF2F2A2A),
                                      letterSpacing: -0.3,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (lastMessageAt != null) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    formatTimestamp(lastMessageAt!),
                                    style: AppThemeKit.caption.copyWith(
                                      fontSize: 11,
                                      color: AppThemeKit.textSecondary.withOpacity(0.6),
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    lastMessage.isNotEmpty
                                        ? lastMessage
                                        : 'Tap to start chatting',
                                    style: AppThemeKit.bodySmall.copyWith(
                                      fontSize: 13,
                                      color: const Color(0xFF8E8E93),
                                      fontWeight: FontWeight.w400,
                                      height: 1.3,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (unreadCount > 0) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppThemeKit.rosePink.withOpacity(0.9),
                                      shape: BoxShape.circle,
                                    ),
                                    constraints: const BoxConstraints(
                                      minWidth: 20,
                                      minHeight: 20,
                                    ),
                                    child: Center(
                                      child: Text(
                                        unreadCount > 99 ? '99+' : '$unreadCount',
                                        style: AppThemeKit.caption.copyWith(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                          letterSpacing: 0.2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (isMatched) ...[
                        const SizedBox(width: 10),
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppThemeKit.rosePink.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                // Video call placeholder
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: Center(
                                child: Icon(
                                  Icons.videocam_rounded,
                                  color: AppThemeKit.rosePink,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
      },
    );
  }
}